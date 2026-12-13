import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/auth/approval.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/products/data/in_memory_product_repository.dart';
import 'package:eazy_accounting/features/products/domain/product.dart';
import 'package:eazy_accounting/features/sales/application/sales_service.dart';
import 'package:eazy_accounting/features/sales/data/in_memory_sales_repository.dart';
import 'package:eazy_accounting/features/sales/domain/sale.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money.parse(v);

void main() {
  final sessions = DemoAuthRepository().demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);

  late DateTime now;
  late InMemoryLedgerRepository ledger;
  late InMemorySalesRepository sales;
  late InMemoryProductRepository products;
  late PermissionPolicy policy;
  late TaxSettings tax;
  late SalesService service;
  late Product burger, cola, soldOut;
  var key = 0;
  String k() => 'key-${key++}';

  setUp(() async {
    now = DateTime(2026, 12, 13, 12, 30);
    DateTime clock() => now;
    final audit = InMemoryAuditLog(clock: clock);
    ledger = InMemoryLedgerRepository(audit: audit, clock: clock);
    sales = InMemorySalesRepository();
    products = InMemoryProductRepository(hasSales: sales.hasSales);
    policy = PermissionPolicy.defaults();
    tax = TaxSettings.off;

    final food = await products.saveCategory(name: 'Beef Burgers', revenueAccountCode: '4000');
    final drinks = await products.saveCategory(name: 'Beverages', revenueAccountCode: '4100');
    ProductInput p(String cat, String name, String sku, String price, {bool available = true}) =>
        ProductInput(
          categoryId: cat,
          name: name,
          sku: sku,
          description: '',
          sellingPrice: rm(price),
          costPrice: null,
          isAvailable: available,
          trackInventory: false,
        );
    burger = await products.saveProduct(p(food.id, 'Classic Beef', 'BB-1', '12.90'));
    cola = await products.saveProduct(p(drinks.id, 'Cola', 'DR-1', '3.50'));
    soldOut = await products.saveProduct(p(food.id, 'Wagyu', 'BB-9', '39.90', available: false));

    service = SalesService(
      ledger: ledger,
      sales: sales,
      products: products,
      approvals: ApprovalService(
        approvers: [
          ApproverCredential.fromPin(userId: owner.user.id, role: Role.owner, pin: '1111'),
          ApproverCredential.fromPin(userId: manager.user.id, role: Role.manager, pin: '2222'),
        ],
        policy: () => policy,
      ),
      audit: audit,
      clock: clock,
      taxSettings: () => tax,
      policy: () => policy,
    );
  });

  /// Account code → [debit, credit] for one journal entry.
  Future<Map<String, List<Money>>> journal(String entryId) async {
    final accounts = {for (final a in await ledger.accounts()) a.id: a.code};
    final entry = (await ledger.entries()).firstWhere((e) => e.id == entryId);
    final out = <String, List<Money>>{};
    for (final l in entry.lines) {
      final code = accounts[l.accountId]!;
      final cur = out[code] ?? [Money.zero, Money.zero];
      out[code] = [cur[0] + l.debit, cur[1] + l.credit];
    }
    return out;
  }

  Future<Sale> sell(List<SaleItemRequest> items,
          {PaymentMethod method = PaymentMethod.cash,
          String? tendered,
          OrderDiscount discount = OrderDiscount.none,
          AppSession? actor,
          String? idempotencyKey}) =>
      service.completeSale(
        actor: actor ?? cashier,
        items: items,
        method: method,
        tendered: tendered == null ? null : rm(tendered),
        discount: discount,
        idempotencyKey: idempotencyKey ?? k(),
      );

  group('complete sale', () {
    test('cash sale posts Dr Cash / Cr Food and Beverage Sales', () async {
      final sale = await sell([
        SaleItemRequest(burger.id, 2),
        SaleItemRequest(cola.id, 1),
      ], tendered: '50.00');

      expect(sale.saleNo, 'S-000001');
      expect(sale.total, rm('29.30'));
      expect(sale.change, rm('20.70'));
      expect(sale.status, SaleStatus.completed);
      expect(sale.cashierId, cashier.user.id);

      final j = await journal(sale.journalEntryId);
      expect(j['1000'], [rm('29.30'), Money.zero]);
      expect(j['4000'], [Money.zero, rm('25.80')]);
      expect(j['4100'], [Money.zero, rm('3.50')]);
      expect((await ledger.trialBalance(now)).isBalanced, isTrue);
    });

    test('prices come from the menu, not the client', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card);
      expect(sale.lines.single.unitPrice, rm('12.90'));
    });

    test('discount, inclusive SST and cash rounding still balance', () async {
      tax = const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: true);
      final sale = await sell(
        [SaleItemRequest(burger.id, 3), SaleItemRequest(cola.id, 2)],
        discount: OrderDiscount.percent(Decimal.parse('7')),
        tendered: '50.00',
      );
      // 38.70 + 7.00 = 45.70; 7% = 3.20 → 42.50; tax inside = 2.41
      expect(sale.subtotal, rm('45.70'));
      expect(sale.discount, rm('3.20'));
      expect(sale.tax, rm('2.41'));
      expect(sale.total, rm('42.50'));

      final j = await journal(sale.journalEntryId);
      expect(j['4800'], [rm('3.20'), Money.zero]);
      expect(j['2200'], [Money.zero, rm('2.41')]);
      final debits = j.values.fold(Money.zero, (s, v) => s + v[0]);
      final credits = j.values.fold(Money.zero, (s, v) => s + v[1]);
      expect(debits, credits);
    });

    test('exclusive SST is credited to SST Payable', () async {
      tax = const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: false);
      final sale = await sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card);
      expect(sale.total, rm('13.67')); // 12.90 + 0.77
      final j = await journal(sale.journalEntryId);
      expect(j['1110'], [rm('13.67'), Money.zero]);
      expect(j['4000'], [Money.zero, rm('12.90')]);
      expect(j['2200'], [Money.zero, rm('0.77')]);
    });

    test('cash rounding up is credited to 7200', () async {
      final sale = await sell([SaleItemRequest(cola.id, 1), SaleItemRequest(burger.id, 1)],
          tendered: '20.00');
      // 16.40 is already a multiple of 5 sen; use a price that is not.
      expect(sale.roundingAdjustment, Money.zero);
      final odd = await products.saveProduct(ProductInput(
        categoryId: burger.categoryId,
        name: 'Odd',
        sku: 'BB-ODD',
        description: '',
        sellingPrice: rm('9.98'),
        costPrice: null,
        isAvailable: true,
        trackInventory: false,
      ));
      final rounded = await sell([SaleItemRequest(odd.id, 1)], tendered: '10.00');
      expect(rounded.total, rm('10.00'));
      final j = await journal(rounded.journalEntryId);
      expect(j['7200'], [Money.zero, rm('0.02')]);
    });

    test('each payment method debits its own account', () async {
      for (final m in PaymentMethod.values) {
        final sale = await sell([SaleItemRequest(cola.id, 1)], method: m, tendered: '3.50');
        final j = await journal(sale.journalEntryId);
        expect(j[m.accountCode]![0], rm('3.50'), reason: m.name);
      }
    });

    test('cash tendered below the total is refused', () async {
      expect(() => sell([SaleItemRequest(burger.id, 1)], tendered: '10.00'),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.insufficientPayment)));
      expect(() => sell([SaleItemRequest(burger.id, 1)]),
          throwsA(isA<SaleException>()));
    });

    test('unavailable or unknown products are refused', () async {
      expect(() => sell([SaleItemRequest(soldOut.id, 1)], method: PaymentMethod.card),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.productUnavailable)));
      expect(() => sell([SaleItemRequest('nope', 1)], method: PaymentMethod.card),
          throwsA(isA<SaleException>()));
    });

    test('a retry with the same key returns the same sale and posts once', () async {
      final a = await sell([SaleItemRequest(burger.id, 1)],
          method: PaymentMethod.card, idempotencyKey: 'tap-1');
      final b = await sell([SaleItemRequest(burger.id, 1)],
          method: PaymentMethod.card, idempotencyKey: 'tap-1');
      expect(b.id, a.id);
      expect(await sales.list(), hasLength(1));
      expect(await ledger.entries(), hasLength(1));
    });

    test('a failed sale leaves no sale and no journal entry', () async {
      await expectLater(sell([SaleItemRequest(burger.id, 1)], tendered: '1.00'),
          throwsA(isA<SaleException>()));
      expect(await sales.list(), isEmpty);
      expect(await ledger.entries(), isEmpty);
    });

    test('needs sales.create', () async {
      policy = policy.withGrant(Role.cashier, Permission.salesCreate, false);
      expect(() => sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.notAuthorised)));
    });

    test('marks products as sold so they are archived, not deleted', () async {
      await sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card);
      expect(await products.deleteProduct(burger.id), DeleteOutcome.archived);
    });
  });

  group('safety', () {
    test('two taps with the same key at once record one sale', () async {
      final key = k();
      final results = await Future.wait([
        sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card, idempotencyKey: key),
        sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card, idempotencyKey: key),
      ]);
      expect(results[0].id, results[1].id);
      expect(await sales.list(), hasLength(1));
    });

    test('a sale is refused when the price changed after it was shown', () async {
      await expectLater(
        service.completeSale(
          actor: cashier,
          items: [SaleItemRequest(burger.id, 1)],
          method: PaymentMethod.card,
          expectedTotal: rm('11.90'), // menu says 12.90
          idempotencyKey: k(),
        ),
        throwsA(isA<SaleException>()
            .having((e) => e.code, 'code', SaleErrorCode.totalChanged)
            .having((e) => e.message, 'message', contains('RM 12.90'))),
      );
      expect(await sales.list(), isEmpty);
    });

    test('two refunds of the same last item at once refund it only once', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card);
      final results = await Future.wait([
        service
            .refundSale(actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k())
            .then<Object>((r) => r, onError: (Object e) => e),
        service
            .refundSale(actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k())
            .then<Object>((r) => r, onError: (Object e) => e),
      ]);
      expect(results.whereType<Refund>(), hasLength(1));
      expect(results.whereType<SaleException>(), hasLength(1));
    });
  });

  group('void', () {
    test('posts a mirror entry and the ledger nets to zero', () async {
      final sale = await sell([SaleItemRequest(burger.id, 2)], tendered: '30.00');
      final voided = await service.voidSale(
          actor: manager, saleId: sale.id, reason: 'Wrong order', idempotencyKey: k());

      expect(voided.status, SaleStatus.voided);
      expect(voided.voidedBy, manager.user.id);
      final cash = (await ledger.balances(asOf: now)).firstWhere((b) => b.account.code == '1000');
      expect(cash.net, Money.zero);
      final food = (await ledger.balances(asOf: now)).firstWhere((b) => b.account.code == '4000');
      expect(food.net, Money.zero);
    });

    test('a cashier needs a manager PIN', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], tendered: '20.00');
      expect(
          () => service.voidSale(
              actor: cashier, saleId: sale.id, reason: 'x', idempotencyKey: k()),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.notAuthorised)));
      final voided = await service.voidSale(
          actor: cashier,
          saleId: sale.id,
          reason: 'Customer left',
          approverPin: '2222',
          idempotencyKey: k());
      expect(voided.voidedBy, manager.user.id);
    });

    test('only on the same business day', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], tendered: '20.00');
      now = now.add(const Duration(days: 1));
      expect(
          () => service.voidSale(
              actor: owner, saleId: sale.id, reason: 'late', idempotencyKey: k()),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.voidNotAllowed)));
    });

    test('cannot void twice; retry with the same key is fine', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], tendered: '20.00');
      await service.voidSale(actor: owner, saleId: sale.id, reason: 'x', idempotencyKey: 'v1');
      final again = await service.voidSale(
          actor: owner, saleId: sale.id, reason: 'x', idempotencyKey: 'v1');
      expect(again.status, SaleStatus.voided);
      expect(await ledger.entries(), hasLength(2));
      expect(
          () => service.voidSale(actor: owner, saleId: sale.id, reason: 'x', idempotencyKey: 'v2'),
          throwsA(isA<SaleException>()));
    });

    test('requires a reason', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], tendered: '20.00');
      expect(
          () => service.voidSale(actor: owner, saleId: sale.id, reason: ' ', idempotencyKey: k()),
          throwsA(isA<SaleException>()));
    });
  });

  group('refund', () {
    test('partial refund posts Sales Returns and pays back cash', () async {
      final sale = await sell([SaleItemRequest(burger.id, 2), SaleItemRequest(cola.id, 1)],
          tendered: '30.00');
      final refund = await service.refundSale(
        actor: manager,
        saleId: sale.id,
        quantities: {1: 1},
        reason: 'Burger was cold',
        idempotencyKey: k(),
      );
      expect(refund.refundNo, 'R-000001');
      expect(refund.amountPaid, rm('12.90'));

      final j = await journal(refund.journalEntryId);
      expect(j['4900'], [rm('12.90'), Money.zero]);
      expect(j['1000'], [Money.zero, rm('12.90')]);

      final updated = await sales.byId(sale.id);
      expect(updated!.status, SaleStatus.partiallyRefunded);
      expect(updated.lines.first.refundedQuantity, 1);
    });

    test('SST share is taken back out of SST Payable', () async {
      tax = const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: false);
      final sale = await sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card);
      final refund = await service.refundSale(
          actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k());
      final j = await journal(refund.journalEntryId);
      expect(j['2200'], [rm('0.77'), Money.zero]);
      expect(j['4900'], [rm('12.90'), Money.zero]);
      expect(j['1110'], [Money.zero, rm('13.67')]);
    });

    test('refunding everything returns exactly what was paid', () async {
      final odd = await products.saveProduct(ProductInput(
        categoryId: burger.categoryId,
        name: 'Odd',
        sku: 'BB-ODD',
        description: '',
        sellingPrice: rm('3.33'),
        costPrice: null,
        isAvailable: true,
        trackInventory: false,
      ));
      final sale = await sell([SaleItemRequest(odd.id, 3)], tendered: '10.00');
      expect(sale.total, rm('10.00')); // 9.99 rounded
      final r1 = await service.refundSale(
          actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k());
      final r2 = await service.refundSale(
          actor: owner, saleId: sale.id, quantities: {1: 2}, reason: 'x', idempotencyKey: k());
      expect(r1.amountPaid + r2.amountPaid, rm('10.00'));
      expect((await sales.byId(sale.id))!.status, SaleStatus.refunded);
      expect((await ledger.trialBalance(now)).isBalanced, isTrue);
      final cash = (await ledger.balances(asOf: now)).firstWhere((b) => b.account.code == '1000');
      expect(cash.net, Money.zero);
    });

    test('the refund quote shown before confirming equals what is paid', () async {
      final odd = await products.saveProduct(ProductInput(
        categoryId: burger.categoryId,
        name: 'Odd',
        sku: 'BB-ODD',
        description: '',
        sellingPrice: rm('3.33'),
        costPrice: null,
        isAvailable: true,
        trackInventory: false,
      ));
      var sale = await sell([SaleItemRequest(odd.id, 3)], tendered: '10.00');
      final q1 = service.quoteRefund(sale, {1: 1});
      expect(q1.amountPaid, rm('3.35')); // 3.33 cash-rounded
      final r1 = await service.refundSale(
          actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k());
      expect(r1.amountPaid, q1.amountPaid);

      sale = (await sales.byId(sale.id))!;
      final q2 = service.quoteRefund(sale, {1: 2});
      expect(q2.amountPaid, rm('6.65')); // the rest of RM 10.00
      expect(() => service.quoteRefund(sale, {1: 3}),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.refundExceedsSale)));
    });

    test('cannot refund more than was sold', () async {
      final sale = await sell([SaleItemRequest(burger.id, 1)], tendered: '20.00');
      await service.refundSale(
          actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k());
      expect(
          () => service.refundSale(
              actor: owner, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k()),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.refundExceedsSale)));
      expect(
          () => service.refundSale(
              actor: owner, saleId: sale.id, quantities: {9: 1}, reason: 'x', idempotencyKey: k()),
          throwsA(isA<SaleException>()));
    });

    test('cannot refund a voided sale, nor void a refunded one', () async {
      final a = await sell([SaleItemRequest(burger.id, 1)], tendered: '20.00');
      await service.voidSale(actor: owner, saleId: a.id, reason: 'x', idempotencyKey: k());
      expect(
          () => service.refundSale(
              actor: owner, saleId: a.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k()),
          throwsA(isA<SaleException>()));

      final b = await sell([SaleItemRequest(burger.id, 2)], tendered: '30.00');
      await service.refundSale(
          actor: owner, saleId: b.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k());
      expect(() => service.voidSale(actor: owner, saleId: b.id, reason: 'x', idempotencyKey: k()),
          throwsA(isA<SaleException>()
              .having((e) => e.code, 'code', SaleErrorCode.voidNotAllowed)));
    });

    test('a cashier needs a PIN; retry with the same key refunds once', () async {
      final sale = await sell([SaleItemRequest(burger.id, 2)], tendered: '30.00');
      expect(
          () => service.refundSale(
              actor: cashier, saleId: sale.id, quantities: {1: 1}, reason: 'x', idempotencyKey: k()),
          throwsA(isA<SaleException>()));
      final r = await service.refundSale(
          actor: cashier,
          saleId: sale.id,
          quantities: {1: 1},
          reason: 'x',
          approverPin: '1111',
          idempotencyKey: 'ref-1');
      final again = await service.refundSale(
          actor: cashier,
          saleId: sale.id,
          quantities: {1: 1},
          reason: 'x',
          approverPin: '1111',
          idempotencyKey: 'ref-1');
      expect(again.id, r.id);
      expect(r.approvedBy, owner.user.id);
      expect((await sales.byId(sale.id))!.lines.first.refundedQuantity, 1);
    });
  });

  group('history', () {
    test('cashiers only see their own sales; search by number or product', () async {
      await sell([SaleItemRequest(burger.id, 1)], method: PaymentMethod.card, actor: cashier);
      await sell([SaleItemRequest(cola.id, 1)], method: PaymentMethod.card, actor: manager);

      expect(await service.history(actor: cashier), hasLength(1));
      expect(await service.history(actor: manager), hasLength(2));
      expect(await service.history(actor: owner, query: 'cola'), hasLength(1));
      expect(await service.history(actor: owner, query: 'S-000001'), hasLength(1));
      expect(
          await service.history(
              actor: owner, from: DateTime(2026, 12, 14), to: DateTime(2026, 12, 14)),
          isEmpty);
    });
  });
}
