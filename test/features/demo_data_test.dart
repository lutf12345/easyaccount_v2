import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/core/auth/approval.dart';
import 'package:eazy_accounting/core/auth/auth_providers.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/application/ledger_providers.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/products/domain/product.dart';
import 'package:eazy_accounting/features/sales/application/pos_providers.dart';
import 'package:eazy_accounting/features/sales/domain/sale.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 13, 12);
  late ProviderContainer c;

  setUp(() async {
    c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => today)]);
    addTearDown(c.dispose);
    await c.read(demoDataProvider.future);
  });

  test('demo menu has six categories and every product is valid', () async {
    final repo = c.read(productRepositoryProvider);
    final categories = await repo.categories();
    final products = await repo.products();

    expect(categories, hasLength(6));
    expect(products.length, inInclusiveRange(14, 20));
    final ids = {for (final cat in categories) cat.id};
    for (final p in products) {
      expect(ids, contains(p.categoryId), reason: p.name);
      expect(p.sellingPrice.isNegative || p.sellingPrice.isZero, isFalse, reason: p.name);
      expect(p.sellingPrice.rounded(), p.sellingPrice, reason: p.name);
      expect(p.sku, isNotEmpty);
    }
    expect({for (final p in products) p.sku}, hasLength(products.length));
    for (final cat in categories) {
      expect(revenueAccountChoices.keys, contains(cat.revenueAccountCode));
    }
  });

  test('seeding runs once even if asked again', () async {
    c.invalidate(demoDataProvider);
    await c.read(demoDataProvider.future);
    expect(await c.read(productRepositoryProvider).categories(), hasLength(6));
  });

  test('the last six days have sales, posted to the ledger, and today has none', () async {
    final owner = await c.read(authRepositoryProvider).signInAsDemo(Role.owner);
    final sales = await c.read(salesServiceProvider).history(actor: owner);
    final days = {for (final s in sales) dateOnly(s.businessDate)};

    expect(days, hasLength(6));
    expect(days, isNot(contains(dateOnly(today))));
    expect(sales.every((s) => s.status == SaleStatus.completed), isTrue);

    final ledger = c.read(ledgerRepositoryProvider);
    final entries = await ledger.entries();
    expect(entries.where((e) => e.sourceId != null && sales.any((s) => s.id == e.sourceId)),
        hasLength(sales.length));
    final tb = await ledger.trialBalance(dateOnly(today));
    expect(tb.isBalanced, isTrue);
  });

  test('one expense waits for approval', () async {
    final pending = await c
        .read(expenseServiceProvider)
        .list(status: ExpenseStatus.pendingApproval);
    expect(pending, hasLength(1));
  });

  test('demo approval PINs: manager 2222 may approve a void, a wrong PIN may not', () async {
    final cashier = await c.read(authRepositoryProvider).signInAsDemo(Role.cashier);
    final approvals = c.read(approvalServiceProvider);
    expect(
      approvals.authorise(actor: cashier, permission: Permission.salesVoid, approverPin: '2222'),
      isNotEmpty,
    );
    expect(
      () => approvals.authorise(
          actor: cashier, permission: Permission.salesVoid, approverPin: '9999'),
      throwsA(isA<NotAuthorisedException>()),
    );
  });

  test('a sale bumps the data revision so screens refresh', () async {
    final cashier = await c.read(authRepositoryProvider).signInAsDemo(Role.cashier);
    final before = c.read(dataRevisionProvider);
    final product = (await c.read(productRepositoryProvider).products()).first;
    await c.read(salesServiceProvider).completeSale(
          actor: cashier,
          items: [SaleItemRequest(product.id, 1)],
          method: PaymentMethod.card,
          idempotencyKey: 'demo-test-1',
        );
    expect(c.read(dataRevisionProvider), greaterThan(before));
  });

  test('only the owner changes tax settings', () async {
    const sst = TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: false);
    await c.read(sessionProvider.notifier).signInAsDemo(Role.manager);
    expect(() => c.read(taxSettingsProvider.notifier).update(sst), throwsStateError);

    await c.read(sessionProvider.notifier).signInAsDemo(Role.owner);
    c.read(taxSettingsProvider.notifier).update(sst);
    expect(c.read(taxSettingsProvider), sst);
  });

  test('the cart follows menu price changes and drops removed items', () async {
    final repo = c.read(productRepositoryProvider);
    final menu = await c.read(menuProvider.future);
    final burger = menu.products.firstWhere((p) => p.sku == 'BEEF-01');
    final tea = menu.products.firstWhere((p) => p.sku == 'BEV-01');
    final cart = c.read(cartProvider.notifier)
      ..add(burger, menu.categoryOf(burger)!)
      ..add(tea, menu.categoryOf(tea)!);

    await repo.saveProduct(
        ProductInput(
          categoryId: burger.categoryId,
          name: burger.name,
          sku: burger.sku,
          description: '',
          sellingPrice: Money.parse('14.90'),
          costPrice: burger.costPrice,
          isAvailable: true,
          trackInventory: false,
        ),
        id: burger.id);
    await repo.deleteProduct(tea.id);
    cart.reprice(await repo.products());

    final lines = c.read(cartProvider).lines;
    expect(lines, hasLength(1));
    expect(lines.single.unitPrice, Money.parse('14.90'));
  });
}
