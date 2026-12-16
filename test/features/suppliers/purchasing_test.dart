import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/core/auth/auth_providers.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/application/ledger_providers.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/inventory/domain/inventory.dart';
import 'package:eazy_accounting/features/suppliers/application/purchasing_service.dart';
import 'package:eazy_accounting/features/suppliers/domain/purchasing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money(Decimal.parse(v));
Decimal q(String v) => Decimal.parse(v);

void main() {
  final today = DateTime(2026, 12, 13, 12);
  late ProviderContainer c;
  late PurchasingService purchasing;
  late AppSession manager;
  late AppSession cashier;
  late Supplier meat;
  var n = 0;
  String k() => 'k${n++}';
  final exp = {for (var i = 1; i <= 3; i++) i: DateTime(2027, 1, 30)};

  Future<Money> apBalance() async {
    final ledger = c.read(ledgerRepositoryProvider);
    final b = (await ledger.balances(asOf: today)).singleWhere((b) => b.account.code == '2000');
    return b.normalBalance;
  }

  Future<Ingredient> ing(String name) async =>
      (await c.read(inventoryServiceProvider).ingredients()).firstWhere((i) => i.name == name);

  setUp(() async {
    c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => today)]);
    addTearDown(c.dispose);
    await c.read(demoDataProvider.future);
    purchasing = c.read(purchasingServiceProvider);
    final auth = c.read(authRepositoryProvider);
    manager = await auth.signInAsDemo(Role.manager);
    cashier = await auth.signInAsDemo(Role.cashier);
    meat = await purchasing.saveSupplier(actor: manager, name: 'Test Meats', termsDays: 30);
  });

  test('done when: order, partial receipts, invoice and payment leave AP at zero', () async {
    final apBefore = await apBalance();
    final patty = await ing('Beef patty 100g');
    final bun = await ing('Brioche bun');
    final pattyBefore = patty.stock;

    final po = await purchasing.createPurchaseOrder(actor: manager, supplierId: meat.id, lines: [
      (ingredientId: patty.id, quantity: q('200'), total: rm('446.00')),
      (ingredientId: bun.id, quantity: q('100'), total: rm('80.00')),
    ], idempotencyKey: k());
    expect(po.total, rm('526.00'));

    await purchasing.receive(actor: manager, purchaseOrderId: po.id, quantities: {1: q('120')}, expiryDates: exp, idempotencyKey: k());
    expect(purchasing.purchaseOrder(po.id)!.status, PurchaseOrderStatus.partlyReceived);
    await purchasing.receive(
        actor: manager, purchaseOrderId: po.id, quantities: {1: q('80'), 2: q('100')}, expiryDates: exp, idempotencyKey: k());
    final received = purchasing.purchaseOrder(po.id)!;
    expect(received.status, PurchaseOrderStatus.received);
    expect(received.receivedValue, rm('526.00'), reason: 'the last units take what is left of the price');
    expect(await apBalance() - apBefore, rm('526.00'));

    final patty2 = (await ing('Beef patty 100g')).stock;
    expect(patty2.quantity - pattyBefore.quantity, q('200'));
    expect(patty2.value - pattyBefore.value, rm('446.00'));
    expect(purchasing.priceHistory(patty.id).map((p) => p.unitCost), [q('2.23'), q('2.23')]);

    final inv = await purchasing.recordInvoice(
        actor: manager, purchaseOrderId: po.id, reference: 'SFM-1182', date: today, amount: rm('526.00'),
        idempotencyKey: k());
    expect(inv.variance, Money.zero);
    expect(inv.dueDate, DateTime(2027, 1, 12));
    await purchasing.pay(
        actor: manager, invoiceId: inv.id, amount: rm('300.00'), paidFrom: ExpensePaidFrom.bank, date: today,
        idempotencyKey: k());
    expect(purchasing.payablesOwed(), rm('226.00'));
    final key = k();
    await purchasing.pay(
        actor: manager, invoiceId: inv.id, amount: rm('226.00'), paidFrom: ExpensePaidFrom.cash, date: today,
        idempotencyKey: key);
    await purchasing.pay(
        actor: manager, invoiceId: inv.id, amount: rm('226.00'), paidFrom: ExpensePaidFrom.cash, date: today,
        idempotencyKey: key);

    expect(await apBalance(), apBefore, reason: 'AP back where it started');
    expect(purchasing.payablesOwed(), Money.zero);
    expect(purchasing.invoices().single.isPaid, isTrue);
  });

  test('an invoice for more than was received posts the difference to cost of goods sold', () async {
    final cola = await ing('Soft drink can 320ml');
    final po = await purchasing.createPurchaseOrder(actor: manager, supplierId: meat.id, lines: [
      (ingredientId: cola.id, quantity: q('48'), total: rm('62.40')),
    ], idempotencyKey: k());
    await purchasing.receive(actor: manager, purchaseOrderId: po.id, quantities: {1: q('48')}, expiryDates: exp, idempotencyKey: k());
    final apBefore = await apBalance();
    final inv = await purchasing.recordInvoice(
        actor: manager, purchaseOrderId: po.id, reference: 'A1', date: today, amount: rm('65.40'),
        idempotencyKey: k());
    expect(inv.variance, rm('3.00'));
    expect(await apBalance() - apBefore, rm('3.00'));
    expect(purchasing.payablesOwed(), rm('65.40'));
  });

  test('cannot over-receive, invoice nothing, overpay, or act without permission', () async {
    final bun = await ing('Brioche bun');
    final po = await purchasing.createPurchaseOrder(actor: manager, supplierId: meat.id, lines: [
      (ingredientId: bun.id, quantity: q('10'), total: rm('8.00')),
    ], idempotencyKey: k());
    await expectLater(
        purchasing.receive(actor: manager, purchaseOrderId: po.id, quantities: {1: q('11')}, expiryDates: exp, idempotencyKey: k()),
        throwsA(isA<PurchasingException>()));
    await expectLater(
        purchasing.recordInvoice(
            actor: manager, purchaseOrderId: po.id, reference: 'X', date: today, amount: rm('8.00'), idempotencyKey: k()),
        throwsA(isA<PurchasingException>()));
    await expectLater(purchasing.saveSupplier(actor: cashier, name: 'Nope'), throwsA(isA<PurchasingException>()));
    await purchasing.receive(actor: manager, purchaseOrderId: po.id, quantities: {1: q('10')}, expiryDates: exp, idempotencyKey: k());
    final inv = await purchasing.recordInvoice(
        actor: manager, purchaseOrderId: po.id, reference: 'X', date: today, amount: rm('8.00'), idempotencyKey: k());
    await expectLater(
        purchasing.pay(
            actor: manager, invoiceId: inv.id, amount: rm('8.01'), paidFrom: ExpensePaidFrom.bank, date: today,
            idempotencyKey: k()),
        throwsA(isA<PurchasingException>()));
  });

  test('ageing groups unpaid invoices by days since the invoice', () async {
    final bun = await ing('Brioche bun');
    for (final (days, amount) in [(5, '10.00'), (45, '20.00'), (90, '30.00')]) {
      final po = await purchasing.createPurchaseOrder(actor: manager, supplierId: meat.id, lines: [
        (ingredientId: bun.id, quantity: q('1'), total: rm(amount)),
      ], idempotencyKey: k());
      await purchasing.receive(actor: manager, purchaseOrderId: po.id, quantities: {1: q('1')}, expiryDates: exp, idempotencyKey: k());
      await purchasing.recordInvoice(
          actor: manager, purchaseOrderId: po.id, reference: 'D$days',
          date: today.subtract(Duration(days: days)), amount: rm(amount), idempotencyKey: k());
    }
    final row = purchasing.ageing(today).single;
    expect([row.days0to30, row.days31to60, row.over60], [rm('10.00'), rm('20.00'), rm('30.00')]);
  });
}
