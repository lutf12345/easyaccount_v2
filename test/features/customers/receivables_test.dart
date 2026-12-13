import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/customers/application/receivables_service.dart';
import 'package:eazy_accounting/features/customers/domain/receivables.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money(Decimal.parse(v));

void main() {
  final today = DateTime(2026, 12, 13);
  late InMemoryLedgerRepository ledger;
  late ReceivablesService ar;
  late AppSession manager;
  late AppSession cashier;
  var tax = TaxSettings.off;
  var n = 0;
  String k() => 'k${n++}';

  Future<Map<String, Money>> balances() async => {
        for (final b in await ledger.balances(asOf: today.add(const Duration(days: 90))))
          if (!b.net.isZero) b.account.code: b.net,
      };

  setUp(() async {
    tax = TaxSettings.off;
    ledger = InMemoryLedgerRepository(audit: InMemoryAuditLog());
    ar = ReceivablesService(ledger: ledger, policy: PermissionPolicy.defaults, taxSettings: () => tax);
    final auth = DemoAuthRepository();
    manager = await auth.signInAsDemo(Role.manager);
    cashier = await auth.signInAsDemo(Role.cashier);
  });

  test('a catering invoice and its payments leave receivables at zero', () async {
    final c = await ar.saveCustomer(actor: manager, name: 'Syarikat Maju Event', termsDays: 14);
    final inv = await ar.createInvoice(actor: manager, customerId: c.id, date: today, lines: [
      InvoiceLine(description: '60 Classic Smash sets', revenueCode: '4000', amount: rm('1080.00')),
      InvoiceLine(description: '60 soft drinks', revenueCode: '4100', amount: rm('180.00')),
    ], idempotencyKey: k());
    expect(inv.dueDate, DateTime(2026, 12, 27));
    expect(await balances(), {'1200': rm('1260.00'), '4000': rm('-1080.00'), '4100': rm('-180.00')});

    await ar.receive(
        actor: manager, invoiceId: inv.id, amount: rm('500.00'), paidTo: ExpensePaidFrom.bank, date: today,
        idempotencyKey: k());
    expect(ar.receivablesOwed(), rm('760.00'));
    expect((await balances())['1200'], ar.receivablesOwed());
    final key = k();
    for (var i = 0; i < 2; i++) {
      await ar.receive(
          actor: manager, invoiceId: inv.id, amount: rm('760.00'), paidTo: ExpensePaidFrom.cash, date: today,
          idempotencyKey: key);
    }
    expect((await balances())['1200'], isNull);
    expect(ar.invoices().single.isPaid, isTrue);
  });

  test('SST is added on top, or taken out when prices include it', () async {
    final c = await ar.saveCustomer(actor: manager, name: 'Kolej Shah Alam');
    tax = const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: false);
    final a = await ar.createInvoice(actor: manager, customerId: c.id, date: today, lines: [
      InvoiceLine(description: 'Lunch boxes', revenueCode: '4000', amount: rm('1000.00')),
    ], idempotencyKey: k());
    expect([a.tax, a.total], [rm('60.00'), rm('1060.00')]);
    tax = const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: true);
    final b = await ar.createInvoice(actor: manager, customerId: c.id, date: today, lines: [
      InvoiceLine(description: 'Lunch boxes', revenueCode: '4000', amount: rm('1060.00')),
    ], idempotencyKey: k());
    expect([b.tax, b.total], [rm('60.00'), rm('1060.00')]);
    final bal = await balances();
    expect(bal['2200'], rm('-120.00'));
    expect(bal['4000'], rm('-2000.00'));
    expect(bal['1200'], rm('2120.00'));
  });

  test('ageing by days past due, and the rules hold', () async {
    final c = await ar.saveCustomer(actor: manager, name: 'Late Payer', termsDays: 0);
    for (final days in [0, 20, 45, 90]) {
      await ar.createInvoice(actor: manager, customerId: c.id, date: today.subtract(Duration(days: days)), lines: [
        InvoiceLine(description: 'Order', revenueCode: '4200', amount: rm('10.00')),
      ], idempotencyKey: k());
    }
    final row = ar.ageing(today).single;
    expect([row.notDue, row.overdue1to30, row.overdue31to60, row.overdueOver60],
        [rm('10.00'), rm('10.00'), rm('10.00'), rm('10.00')]);
    await expectLater(ar.saveCustomer(actor: cashier, name: 'X'), throwsA(isA<ReceivablesException>()));
    await expectLater(
        ar.receive(
            actor: manager, invoiceId: ar.invoices().first.id, amount: rm('10.01'), paidTo: ExpensePaidFrom.bank,
            date: today, idempotencyKey: k()),
        throwsA(isA<ReceivablesException>()));
  });
}
