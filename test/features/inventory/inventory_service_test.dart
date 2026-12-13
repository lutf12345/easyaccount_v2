import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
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
import 'package:flutter_test/flutter_test.dart';

Decimal q(String v) => Decimal.parse(v);
Money rm(String v) => Money.parse(v);

void main() {
  final sessions = DemoAuthRepository().demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);
  final today = DateTime(2026, 12, 13);

  late InMemoryLedgerRepository ledger;
  late InventoryService service;
  late InMemoryProductRepository products;
  var n = 0;
  String k() => 'k${n++}';

  setUp(() {
    DateTime clock() => DateTime(2026, 12, 13, 15);
    final audit = InMemoryAuditLog(clock: clock);
    ledger = InMemoryLedgerRepository(audit: audit, clock: clock);
    products = InMemoryProductRepository(hasSales: (_) => false);
    service = InventoryService(
      ledger: ledger,
      repo: InMemoryInventoryRepository(),
      products: products,
      audit: audit,
      clock: clock,
      policy: PermissionPolicy.defaults,
    );
  });

  IngredientInput input({
    String name = 'Beef patty 120g',
    BaseUnit unit = BaseUnit.pcs,
    PurchaseUnit? purchase,
    InventoryAccount account = InventoryAccount.food,
    String min = '40',
    bool expiry = false,
  }) =>
      IngredientInput(
        name: name,
        baseUnit: unit,
        purchaseUnit: purchase,
        account: account,
        minStock: q(min),
        reorderQuantity: q('100'),
        tracksExpiry: expiry,
      );

  Future<Map<String, List<Money>>> journal(String entryId) async {
    final codes = {for (final a in await ledger.accounts()) a.id: a.code};
    final e = (await ledger.entries()).firstWhere((e) => e.id == entryId);
    return {for (final l in e.lines) codes[l.accountId]!: [l.debit, l.credit]};
  }

  Future<Money> balance(String code) async {
    final b = await ledger.balances(asOf: today);
    return b.firstWhere((x) => x.account.code == code).net;
  }

  Future<void> expectGlMatchesValuation() async {
    final valuation = await service.valuation();
    for (final account in InventoryAccount.values) {
      expect(await balance(account.code), valuation[account] ?? Money.zero,
          reason: '${account.code} should equal stock value');
    }
  }

  group('ingredients', () {
    test('creates an ingredient with no stock', () async {
      final i = await service.saveIngredient(actor: manager, input: input());
      expect(i.name, 'Beef patty 120g');
      expect(i.stock.quantity, Decimal.zero);
      expect(i.status, StockStatus.out);
      expect(await service.ingredients(), hasLength(1));
    });

    test('rejects a blank name, a duplicate name and a bad purchase unit', () async {
      await service.saveIngredient(actor: manager, input: input());
      for (final bad in [
        input(name: ' '),
        input(name: 'beef PATTY 120g'),
        input(name: 'Lettuce', purchase: PurchaseUnit(name: 'kg', factor: q('0'))),
        input(name: 'Cheese', min: '-1'),
      ]) {
        await expectLater(service.saveIngredient(actor: manager, input: bad),
            throwsA(isA<InventoryException>()));
      }
    });

    test('a cashier cannot manage stock', () async {
      await expectLater(service.saveIngredient(actor: cashier, input: input()),
          throwsA(isA<InventoryException>()
              .having((e) => e.code, 'code', InventoryErrorCode.notAuthorised)));
    });

    test('editing keeps the stock and the account it is valued in', () async {
      final i = await service.saveIngredient(actor: manager, input: input());
      await service.openingStock(
          actor: manager, ingredientId: i.id, quantity: q('10'), value: rm('25.00'), idempotencyKey: k());
      final edited = await service.saveIngredient(
          actor: manager, id: i.id, input: input(name: 'Beef patty', account: InventoryAccount.packaging));
      expect(edited.name, 'Beef patty');
      expect(edited.stock.quantity, q('10'));
      expect(edited.account, InventoryAccount.food, reason: 'moving value between accounts would unbalance the GL');
    });
  });

  group('stock movements', () {
    late Ingredient patty;
    setUp(() async {
      patty = await service.saveIngredient(actor: manager, input: input());
    });

    test('opening stock debits inventory and credits opening balance equity', () async {
      final m = await service.openingStock(
          actor: owner, ingredientId: patty.id, quantity: q('100'), value: rm('250.00'), idempotencyKey: k());
      expect(m.type, MovementType.opening);
      expect(await journal(m.journalEntryId!), {
        '1300': [rm('250.00'), Money.zero],
        '3900': [Money.zero, rm('250.00')],
      });
      await expectGlMatchesValuation();
    });

    test('stock in by purchase unit converts to base units and credits where it was paid from',
        () async {
      final lettuce = await service.saveIngredient(
          actor: manager,
          input: input(name: 'Lettuce', unit: BaseUnit.g, purchase: PurchaseUnit(name: 'kg', factor: q('1000'))));
      final m = await service.stockIn(
        actor: manager,
        ingredientId: lettuce.id,
        quantity: q('2.5'),
        inPurchaseUnits: true,
        cost: rm('17.50'),
        paidFrom: ExpensePaidFrom.unpaid,
        supplier: 'Pasar Borong Selayang',
        idempotencyKey: k(),
      );
      expect(m.quantity, q('2500'));
      expect(await journal(m.journalEntryId!), {
        '1300': [rm('17.50'), Money.zero],
        '2000': [Money.zero, rm('17.50')],
      });
      final after = (await service.ingredients()).firstWhere((i) => i.id == lettuce.id);
      expect(after.stock.averageCost, q('0.007'));
    });

    test('retrying stock in with the same key records it once', () async {
      final key = k();
      Future<StockMovement> go() => service.stockIn(
          actor: manager,
          ingredientId: patty.id,
          quantity: q('50'),
          cost: rm('130.00'),
          paidFrom: ExpensePaidFrom.cash,
          idempotencyKey: key);
      final a = await go();
      final b = await go();
      expect(b.id, a.id);
      expect((await service.ingredients()).single.stock.quantity, q('50'));
      expect(await ledger.entries(), hasLength(1));
    });

    test('a count below the books posts shrinkage; above posts a gain at average cost', () async {
      await service.stockIn(
          actor: manager, ingredientId: patty.id, quantity: q('100'), cost: rm('260.00'),
          paidFrom: ExpensePaidFrom.bank, idempotencyKey: k());
      final loss = await service.count(
          actor: manager, ingredientId: patty.id, counted: q('97'), reason: 'Weekly count', idempotencyKey: k());
      expect(loss!.quantity, q('-3'));
      expect(await journal(loss.journalEntryId!), {
        '5110': [rm('7.80'), Money.zero],
        '1300': [Money.zero, rm('7.80')],
      });
      final gain = await service.count(
          actor: manager, ingredientId: patty.id, counted: q('99'), reason: 'Found a box', idempotencyKey: k());
      expect(await journal(gain!.journalEntryId!), {
        '1300': [rm('5.20'), Money.zero],
        '5110': [Money.zero, rm('5.20')],
      });
      expect(
          await service.count(
              actor: manager, ingredientId: patty.id, counted: q('99'), reason: 'Same', idempotencyKey: k()),
          isNull,
          reason: 'no difference, nothing to post');
      await expectGlMatchesValuation();
    });

    test('waste posts to waste and spoilage and needs a reason', () async {
      await service.stockIn(
          actor: manager, ingredientId: patty.id, quantity: q('10'), cost: rm('26.00'),
          paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
      await expectLater(
          service.waste(actor: manager, ingredientId: patty.id, quantity: q('2'), reason: '', idempotencyKey: k()),
          throwsA(isA<InventoryException>()));
      final w = await service.waste(
          actor: manager, ingredientId: patty.id, quantity: q('2'), reason: 'Dropped', idempotencyKey: k());
      expect(await journal(w.journalEntryId!), {
        '5100': [rm('5.20'), Money.zero],
        '1300': [Money.zero, rm('5.20')],
      });
    });

    test('quantities must be positive with at most 3 decimal places', () async {
      for (final bad in ['0', '-1', '1.0005']) {
        await expectLater(
            service.stockIn(
                actor: manager, ingredientId: patty.id, quantity: q(bad), cost: rm('1.00'),
                paidFrom: ExpensePaidFrom.cash, idempotencyKey: k()),
            throwsA(isA<InventoryException>()),
            reason: bad);
      }
    });

    test('movement history lists every change, newest first', () async {
      await service.openingStock(
          actor: owner, ingredientId: patty.id, quantity: q('10'), value: rm('25.00'), idempotencyKey: k());
      await service.waste(
          actor: manager, ingredientId: patty.id, quantity: q('1'), reason: 'Burnt', idempotencyKey: k());
      final list = await service.movements(ingredientId: patty.id);
      expect(list.map((m) => m.type), [MovementType.waste, MovementType.opening]);
    });

    test('the inventory accounts equal the stock valuation after many random moves', () async {
      final r = Random(7);
      final ids = [
        patty.id,
        (await service.saveIngredient(actor: manager, input: input(name: 'Cola can', account: InventoryAccount.beverages))).id,
        (await service.saveIngredient(actor: manager, input: input(name: 'Burger box', account: InventoryAccount.packaging))).id,
      ];
      for (var i = 0; i < 300; i++) {
        final id = ids[r.nextInt(3)];
        switch (r.nextInt(4)) {
          case 0:
            await service.stockIn(
                actor: manager, ingredientId: id, quantity: q('${1 + r.nextInt(40)}'),
                cost: Money.parse(((r.nextInt(9000) + 1) / 100).toStringAsFixed(2)),
                paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
          case 1:
            final onHand = (await service.ingredient(id))!.stock.quantity;
            final w = q('${1 + r.nextInt(7)}');
            if (w <= onHand) {
              await service.waste(
                  actor: manager, ingredientId: id, quantity: w, reason: 'Spoilt', idempotencyKey: k());
            }
          case 2:
            await service.count(
                actor: manager, ingredientId: id, counted: q('${r.nextInt(30)}'), reason: 'Count', idempotencyKey: k());
          default:
            await service.stockIn(
                actor: manager, ingredientId: id, quantity: q('3'), cost: rm('10.00'),
                paidFrom: ExpensePaidFrom.bank, idempotencyKey: k());
        }
      }
      await expectGlMatchesValuation();
      expect((await ledger.trialBalance(today)).isBalanced, isTrue);
    });
  });

  group('expiry batches and alerts', () {
    test('stock out takes from the batch that expires first', () async {
      final buns = await service.saveIngredient(actor: manager, input: input(name: 'Brioche bun', expiry: true));
      await expectLater(
          service.stockIn(
              actor: manager, ingredientId: buns.id, quantity: q('10'), cost: rm('8.00'),
              paidFrom: ExpensePaidFrom.cash, idempotencyKey: k()),
          throwsA(isA<InventoryException>()),
          reason: 'expiry date is required');
      await service.stockIn(
          actor: manager, ingredientId: buns.id, quantity: q('10'), cost: rm('8.00'),
          paidFrom: ExpensePaidFrom.cash, expiryDate: DateTime(2026, 12, 20), idempotencyKey: k());
      await service.stockIn(
          actor: manager, ingredientId: buns.id, quantity: q('10'), cost: rm('8.00'),
          paidFrom: ExpensePaidFrom.cash, expiryDate: DateTime(2026, 12, 15), idempotencyKey: k());
      await service.waste(actor: manager, ingredientId: buns.id, quantity: q('12'), reason: 'Mould', idempotencyKey: k());
      final batches = await service.batches(buns.id);
      expect({for (final b in batches) b.expiryDate.day: b.remaining}, {15: Decimal.zero, 20: q('8')});
    });

    test('alerts cover out of stock, low stock and batches expiring within 3 days', () async {
      final cheese = await service.saveIngredient(actor: manager, input: input(name: 'Cheese slice', min: '20'));
      await service.saveIngredient(actor: manager, input: input(name: 'Pickles', min: '5'));
      final buns = await service.saveIngredient(actor: manager, input: input(name: 'Bun', min: '5', expiry: true));
      await service.stockIn(
          actor: manager, ingredientId: cheese.id, quantity: q('15'), cost: rm('9.00'),
          paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
      await service.stockIn(
          actor: manager, ingredientId: buns.id, quantity: q('30'), cost: rm('24.00'),
          paidFrom: ExpensePaidFrom.cash, expiryDate: DateTime(2026, 12, 15), idempotencyKey: k());
      final alerts = await service.alerts(today: today);
      expect({for (final a in alerts) a.ingredient.name: a.type}, {
        'Pickles': AlertType.outOfStock,
        'Cheese slice': AlertType.lowStock,
        'Bun': AlertType.expiring,
      });
      expect(alerts.first.type, AlertType.outOfStock, reason: 'most urgent first');
    });
  });

  group('recipes', () {
    late Product burger;
    late Ingredient patty, lettuce;
    setUp(() async {
      final cat = await products.saveCategory(name: 'Burgers', revenueAccountCode: '4000');
      burger = await products.saveProduct(ProductInput(
          categoryId: cat.id, name: 'Classic Smash', sku: 'BEEF-01', description: '',
          sellingPrice: rm('15.90'), costPrice: null, isAvailable: true, trackInventory: false));
      patty = await service.saveIngredient(actor: manager, input: input());
      lettuce = await service.saveIngredient(actor: manager, input: input(name: 'Lettuce', unit: BaseUnit.g));
      await service.stockIn(
          actor: manager, ingredientId: patty.id, quantity: q('100'), cost: rm('260.00'),
          paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
      await service.stockIn(
          actor: manager, ingredientId: lettuce.id, quantity: q('1000'), cost: rm('7.00'),
          paidFrom: ExpensePaidFrom.cash, idempotencyKey: k());
    });

    test('saving a recipe creates a new version and turns on stock tracking', () async {
      final v1 = await service.saveRecipe(
          actor: manager, productId: burger.id, lines: [RecipeLine(ingredientId: patty.id, quantity: q('1'))]);
      final v2 = await service.saveRecipe(actor: manager, productId: burger.id, lines: [
        RecipeLine(ingredientId: patty.id, quantity: q('1')),
        RecipeLine(ingredientId: lettuce.id, quantity: q('20'), wastePercent: q('10')),
      ]);
      expect([v1.version, v2.version], [1, 2]);
      expect((await service.activeRecipe(burger.id))!.id, v2.id);
      expect((await products.productById(burger.id))!.trackInventory, isTrue);
    });

    test('theoretical cost and margin use current average costs and waste', () async {
      await service.saveRecipe(actor: manager, productId: burger.id, lines: [
        RecipeLine(ingredientId: patty.id, quantity: q('1')),
        RecipeLine(ingredientId: lettuce.id, quantity: q('20'), wastePercent: q('10')),
      ]);
      final cost = (await service.recipeCost(burger.id))!;
      // 2.60 + 22 g × 0.007 = 2.754 → 2.75
      expect(cost.total, rm('2.75'));
      expect(cost.foodCostPercent, q('17.3'));
      expect(cost.marginPercent, q('82.7'));
    });

    test('a recipe needs at least one line, known ingredients and positive quantities', () async {
      for (final lines in [
        <RecipeLine>[],
        [RecipeLine(ingredientId: 'nope', quantity: q('1'))],
        [RecipeLine(ingredientId: patty.id, quantity: q('0'))],
        [RecipeLine(ingredientId: patty.id, quantity: q('1')), RecipeLine(ingredientId: patty.id, quantity: q('1'))],
      ]) {
        await expectLater(service.saveRecipe(actor: manager, productId: burger.id, lines: lines),
            throwsA(isA<InventoryException>()));
      }
      await expectLater(
          service.saveRecipe(
              actor: cashier, productId: burger.id, lines: [RecipeLine(ingredientId: patty.id, quantity: q('1'))]),
          throwsA(isA<InventoryException>()));
    });
  });
}
