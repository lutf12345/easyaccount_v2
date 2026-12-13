import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/auth/approval.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/inventory/application/inventory_service.dart';
import 'package:eazy_accounting/features/inventory/data/in_memory_inventory_repository.dart';
import 'package:eazy_accounting/features/inventory/domain/inventory.dart';
import 'package:eazy_accounting/features/products/data/in_memory_product_repository.dart';
import 'package:eazy_accounting/features/products/domain/product.dart';
import 'package:eazy_accounting/features/sales/application/sales_service.dart';
import 'package:eazy_accounting/features/sales/data/in_memory_sales_repository.dart';
import 'package:eazy_accounting/features/sales/domain/sale.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

Decimal q(String v) => Decimal.parse(v);
Money rm(String v) => Money.parse(v);

/// Phase 3 "done when": docs/PLAN.md section 10.
void main() {
  final sessions = DemoAuthRepository().demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);
  final today = DateTime(2026, 12, 13);

  late InMemoryLedgerRepository ledger;
  late InventoryService inventory;
  late SalesService sales;
  late Product burger, cola, fries;
  late Map<String, Ingredient> ing;
  late InMemoryProductRepository products;
  var n = 0;
  String k() => 'k${n++}';

  setUp(() async {
    DateTime clock() => DateTime(2026, 12, 13, 13);
    final audit = InMemoryAuditLog(clock: clock);
    ledger = InMemoryLedgerRepository(audit: audit, clock: clock);
    final salesRepo = InMemorySalesRepository();
    products = InMemoryProductRepository(hasSales: salesRepo.hasSales);
    inventory = InventoryService(
      ledger: ledger,
      repo: InMemoryInventoryRepository(),
      products: products,
      audit: audit,
      clock: clock,
      policy: PermissionPolicy.defaults,
    );
    sales = SalesService(
      ledger: ledger,
      sales: salesRepo,
      products: products,
      inventory: inventory,
      approvals: ApprovalService(
        approvers: [ApproverCredential.fromPin(userId: manager.user.id, role: Role.manager, pin: '2222')],
        policy: PermissionPolicy.defaults,
      ),
      audit: audit,
      clock: clock,
      taxSettings: () => TaxSettings.off,
      policy: PermissionPolicy.defaults,
    );

    final food = await products.saveCategory(name: 'Burgers', revenueAccountCode: '4000');
    final drinks =
        await products.saveCategory(name: 'Beverages', revenueAccountCode: '4100', restockOnRefund: true);
    ProductInput p(String cat, String name, String sku, String price) => ProductInput(
        categoryId: cat, name: name, sku: sku, description: '', sellingPrice: rm(price),
        costPrice: null, isAvailable: true, trackInventory: false);
    burger = await products.saveProduct(p(food.id, 'Classic Smash', 'BEEF-01', '15.90'));
    fries = await products.saveProduct(p(food.id, 'Fries', 'SIDE-01', '6.90'));
    cola = await products.saveProduct(p(drinks.id, 'Cola', 'BEV-01', '3.90'));

    ing = {};
    Future<void> add(String name, BaseUnit unit, InventoryAccount account, String qty, String value) async {
      final i = await inventory.saveIngredient(
          actor: manager,
          input: IngredientInput(
              name: name, baseUnit: unit, purchaseUnit: null, account: account,
              minStock: q('0'), reorderQuantity: q('0'), tracksExpiry: false));
      await inventory.openingStock(
          actor: owner, ingredientId: i.id, quantity: q(qty), value: rm(value), idempotencyKey: k());
      ing[name] = (await inventory.ingredient(i.id))!;
    }

    await add('Patty', BaseUnit.pcs, InventoryAccount.food, '100', '260.00');
    await add('Bun', BaseUnit.pcs, InventoryAccount.food, '100', '80.00');
    await add('Cheese', BaseUnit.pcs, InventoryAccount.food, '100', '60.00');
    await add('Lettuce', BaseUnit.g, InventoryAccount.food, '2000', '14.00');
    await add('Sauce', BaseUnit.g, InventoryAccount.food, '3000', '36.00');
    await add('Burger box', BaseUnit.pcs, InventoryAccount.packaging, '200', '50.00');
    await add('Cola can', BaseUnit.pcs, InventoryAccount.beverages, '48', '62.40');

    await inventory.saveRecipe(actor: manager, productId: burger.id, lines: [
      RecipeLine(ingredientId: ing['Patty']!.id, quantity: q('1')),
      RecipeLine(ingredientId: ing['Bun']!.id, quantity: q('1')),
      RecipeLine(ingredientId: ing['Cheese']!.id, quantity: q('1')),
      RecipeLine(ingredientId: ing['Lettuce']!.id, quantity: q('20')),
      RecipeLine(ingredientId: ing['Sauce']!.id, quantity: q('15')),
      RecipeLine(ingredientId: ing['Burger box']!.id, quantity: q('1')),
    ]);
    await inventory.saveRecipe(
        actor: manager, productId: cola.id, lines: [RecipeLine(ingredientId: ing['Cola can']!.id, quantity: q('1'))]);
  });

  Future<Decimal> stock(String name) async => (await inventory.ingredient(ing[name]!.id))!.stock.quantity;

  Future<Map<String, List<Money>>> journal(String entryId) async {
    final codes = {for (final a in await ledger.accounts()) a.id: a.code};
    final e = (await ledger.entries()).firstWhere((e) => e.id == entryId);
    final out = <String, List<Money>>{};
    for (final l in e.lines) {
      final c = codes[l.accountId]!;
      final cur = out[c] ?? [Money.zero, Money.zero];
      out[c] = [cur[0] + l.debit, cur[1] + l.credit];
    }
    return out;
  }

  Future<void> expectGlMatchesValuation() async {
    final valuation = await inventory.valuation();
    final balances = await ledger.balances(asOf: today);
    for (final a in InventoryAccount.values) {
      expect(balances.firstWhere((b) => b.account.code == a.code).net, valuation[a] ?? Money.zero,
          reason: a.code);
    }
  }

  Future<Sale> sell(List<SaleItemRequest> items, {String? key, PaymentMethod method = PaymentMethod.card}) =>
      sales.completeSale(actor: cashier, items: items, method: method, idempotencyKey: key ?? k());

  test('selling 10 burgers deducts exactly 10 patties, buns, cheese, 200 g lettuce and 150 g sauce',
      () async {
    await sell([SaleItemRequest(burger.id, 10)]);
    expect(await stock('Patty'), q('90'));
    expect(await stock('Bun'), q('90'));
    expect(await stock('Cheese'), q('90'));
    expect(await stock('Lettuce'), q('1800'));
    expect(await stock('Sauce'), q('2850'));
    expect(await stock('Burger box'), q('190'));
    await expectGlMatchesValuation();
  });

  test('the sale entry posts cost of goods sold per inventory account', () async {
    final sale = await sell([SaleItemRequest(burger.id, 10), SaleItemRequest(cola.id, 2)]);
    // Food: 26.00 + 8.00 + 6.00 + 1.40 + 1.80 = 43.20; packaging 2.50; cola 2.60.
    expect(await journal(sale.journalEntryId), {
      '1110': [rm('166.80'), Money.zero],
      '4000': [Money.zero, rm('159.00')],
      '4100': [Money.zero, rm('7.80')],
      '5000': [rm('43.20'), Money.zero],
      '1300': [Money.zero, rm('43.20')],
      '5020': [rm('2.50'), Money.zero],
      '1320': [Money.zero, rm('2.50')],
      '5010': [rm('2.60'), Money.zero],
      '1310': [Money.zero, rm('2.60')],
    });
    expect(sale.lines.map((l) => l.cost), [rm('45.70'), rm('2.60')]);
    expect(sale.lines.map((l) => l.recipeVersion), [1, 1]);
  });

  test('a retried sale deducts once', () async {
    await sell([SaleItemRequest(burger.id, 3)], key: 'same');
    await sell([SaleItemRequest(burger.id, 3)], key: 'same');
    expect(await stock('Patty'), q('97'));
  });

  test('a cart that never completes deducts nothing', () async {
    await expectLater(
        sales.completeSale(
            actor: cashier, items: [SaleItemRequest(burger.id, 2)], method: PaymentMethod.cash,
            tendered: rm('1.00'), idempotencyKey: k()),
        throwsA(isA<SaleException>()));
    expect(await stock('Patty'), q('100'));
    expect(await inventory.movements(ingredientId: ing['Patty']!.id), hasLength(1));
  });

  test('products without a recipe sell without touching stock', () async {
    final sale = await sell([SaleItemRequest(fries.id, 2)]);
    expect(sale.lines.single.cost, isNull);
    expect((await journal(sale.journalEntryId)).keys, isNot(contains('5000')));
  });

  test('selling more than is on hand still completes and reports the shortage', () async {
    final sale = await sell([SaleItemRequest(cola.id, 50)]);
    expect(sale.stockShortages, ['Cola can']);
    expect(await stock('Cola can'), q('-2'));
    await expectGlMatchesValuation();
  });

  test('a void puts every ingredient back at the cost it left at', () async {
    final sale = await sell([SaleItemRequest(burger.id, 3), SaleItemRequest(cola.id, 1)]);
    final voided = await sales.voidSale(actor: manager, saleId: sale.id, reason: 'Wrong order', idempotencyKey: k());
    expect(await stock('Patty'), q('100'));
    expect(await stock('Cola can'), q('48'));
    final j = await journal(voided.voidJournalEntryId!);
    expect(j['1300'], [rm('12.96'), Money.zero]);
    expect(j['5000'], [Money.zero, rm('12.96')]);
    await expectGlMatchesValuation();
    final patty = (await inventory.ingredient(ing['Patty']!.id))!;
    expect(patty.stock.value, rm('260.00'));
  });

  test('a refund restocks sealed drinks but not cooked food', () async {
    final sale = await sell([SaleItemRequest(burger.id, 2), SaleItemRequest(cola.id, 3)]);
    final refund = await sales.refundSale(
        actor: manager, saleId: sale.id, quantities: {1: 1, 2: 2}, reason: 'Customer changed mind',
        idempotencyKey: k());
    expect(await stock('Patty'), q('98'), reason: 'burger was cooked');
    expect(await stock('Cola can'), q('47'));
    final j = await journal(refund.journalEntryId);
    expect(j['1310'], [rm('2.60'), Money.zero]);
    expect(j['5010'], [Money.zero, rm('2.60')]);
    expect(refund.restockedCost, rm('2.60'));
    await expectGlMatchesValuation();
  });

  test('refunding the last can returns exactly what is left of its cost', () async {
    // Make the average awkward: 3 cans for RM 4.00.
    final odd = await inventory.saveIngredient(
        actor: manager,
        input: IngredientInput(
            name: 'Odd can', baseUnit: BaseUnit.pcs, purchaseUnit: null, account: InventoryAccount.beverages,
            minStock: q('0'), reorderQuantity: q('0'), tracksExpiry: false));
    await inventory.stockIn(
        actor: manager, ingredientId: odd.id, quantity: q('3'), cost: rm('4.00'),
        paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
    await inventory.saveRecipe(
        actor: manager, productId: cola.id, lines: [RecipeLine(ingredientId: odd.id, quantity: q('1'))]);
    final sale = await sell([SaleItemRequest(cola.id, 3)]);
    expect(sale.lines.single.cost, rm('4.00'));
    for (var i = 0; i < 3; i++) {
      await sales.refundSale(
          actor: manager, saleId: sale.id, quantities: {1: 1}, reason: 'Flat', idempotencyKey: k());
    }
    final back = (await inventory.ingredient(odd.id))!;
    expect(back.stock.quantity, q('3'));
    expect(back.stock.value, rm('4.00'));
    await expectGlMatchesValuation();
  });

  group('review fixes', () {
    test('a void after a shortfall and a cheap stock in keeps the books equal to the stock', () async {
      final can = ing['Cola can']!;
      await inventory.waste(
          actor: manager, ingredientId: can.id, quantity: q('48'), reason: 'Recall', idempotencyKey: k());
      final short = await sell([SaleItemRequest(cola.id, 10)]); // -10 at the last average 1.30
      expect(short.stockShortages, ['Cola can']);
      await inventory.stockIn(
          actor: manager, ingredientId: can.id, quantity: q('12'), cost: rm('9.60'),
          paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
      expect((await inventory.ingredient(can.id))!.stock.value, rm('1.60'));
      await expectGlMatchesValuation();
      final sale = await sell([SaleItemRequest(cola.id, 2)]);
      expect(sale.lines.single.cost, rm('1.60'));
      await sales.voidSale(actor: manager, saleId: sale.id, reason: 'Mistake', idempotencyKey: k());
      await sales.voidSale(actor: manager, saleId: short.id, reason: 'Mistake', idempotencyKey: k());
      await expectGlMatchesValuation();
      final after = (await inventory.ingredient(can.id))!.stock;
      expect(after.quantity, q('12'));
      expect(after.value.isNegative, isFalse);
    });

    test('waste cannot be more than is on hand', () async {
      await expectLater(
          inventory.waste(
              actor: manager, ingredientId: ing['Cola can']!.id, quantity: q('49'), reason: 'Recall',
              idempotencyKey: k()),
          throwsA(isA<InventoryException>()));
    });

    test('restocking follows the category as it was when the item was sold', () async {
      final sale = await sell([SaleItemRequest(burger.id, 3)]);
      await sales.refundSale(
          actor: manager, saleId: sale.id, quantities: {1: 1}, reason: 'Cold', idempotencyKey: k());
      final food = (await products.categories()).firstWhere((c) => c.name == 'Burgers');
      await products.saveCategory(
          id: food.id, name: food.name, revenueAccountCode: food.revenueAccountCode, restockOnRefund: true);
      await sales.refundSale(
          actor: manager, saleId: sale.id, quantities: {1: 2}, reason: 'Cold', idempotencyKey: k());
      expect(await stock('Patty'), q('97'), reason: 'cooked burgers never go back');
      await expectGlMatchesValuation();
    });

    test('recipe quantities are truncated to 3 decimals and waste allows 2', () async {
      expect(RecipeLine(ingredientId: 'x', quantity: q('0.5'), wastePercent: q('2.5')).quantityUsed, q('0.512'));
      await expectLater(
          inventory.saveRecipe(actor: manager, productId: fries.id, lines: [
            RecipeLine(ingredientId: ing['Sauce']!.id, quantity: q('10'), wastePercent: q('1.234')),
          ]),
          throwsA(isA<InventoryException>()));
    });

    test('random sales, voids, refunds, cheap stock in and counts keep the books equal to stock', () async {
      final r = Random(11);
      final sold = <Sale>[];
      final names = ['Patty', 'Cola can', 'Lettuce', 'Burger box'];
      for (var n = 0; n < 250; n++) {
        switch (r.nextInt(6)) {
          case 0 || 1:
            sold.add(await sell([
              SaleItemRequest(burger.id, 1 + r.nextInt(8)),
              if (r.nextBool()) SaleItemRequest(cola.id, 1 + r.nextInt(9)),
            ]));
          case 2:
            final name = names[r.nextInt(names.length)];
            await inventory.stockIn(
                actor: manager, ingredientId: ing[name]!.id, quantity: q('${1 + r.nextInt(30)}'),
                cost: Money.parse((r.nextInt(3000) / 100).toStringAsFixed(2)),
                paidFrom: ExpensePaidFrom.unpaid, idempotencyKey: k());
          case 3:
            final open = sold.where((s) => s.status == SaleStatus.completed).toList();
            if (open.isEmpty) break;
            final s = open[r.nextInt(open.length)];
            await sales.voidSale(actor: manager, saleId: s.id, reason: 'Test', idempotencyKey: k());
            sold[sold.indexOf(s)] = (await sales.history(actor: manager)).firstWhere((x) => x.id == s.id);
          case 4:
            final open = sold.where((s) => s.status != SaleStatus.voided && s.status != SaleStatus.refunded).toList();
            if (open.isEmpty) break;
            final pick = open[r.nextInt(open.length)].id;
            final s = (await sales.history(actor: manager)).firstWhere((x) => x.id == pick);
            if (s.status == SaleStatus.refunded) break;
            final line = s.lines.firstWhere((l) => l.remainingQuantity > 0);
            await sales.refundSale(
                actor: manager, saleId: s.id, quantities: {line.lineNo: 1 + r.nextInt(line.remainingQuantity)},
                reason: 'Test', idempotencyKey: k());
            sold[sold.indexWhere((x) => x.id == s.id)] =
                (await sales.history(actor: manager)).firstWhere((x) => x.id == s.id);
          default:
            final name = names[r.nextInt(names.length)];
            await inventory.count(
                actor: manager, ingredientId: ing[name]!.id, counted: q('${r.nextInt(40)}'), reason: 'Count',
                idempotencyKey: k());
        }
        for (final i in await inventory.ingredients()) {
          final s = i.stock;
          expect(s.quantity.sign * s.value.value.sign >= 0, isTrue, reason: '${i.name} after step $n');
        }
      }
      await expectGlMatchesValuation();
      expect((await ledger.trialBalance(today)).isBalanced, isTrue);
    });
  });
}
