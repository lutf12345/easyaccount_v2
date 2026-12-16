import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/core/auth/auth_providers.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/application/accounting_providers.dart';
import 'package:eazy_accounting/features/accounting/domain/journal.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/reports/application/report_export.dart';
import 'package:eazy_accounting/features/reports/application/report_providers.dart';
import 'package:eazy_accounting/features/reports/domain/books_health.dart';
import 'package:eazy_accounting/features/reports/domain/report_builder.dart';
import 'package:eazy_accounting/features/reports/domain/report_kind.dart';
import 'package:eazy_accounting/features/reports/domain/report_table.dart';
import 'package:eazy_accounting/features/sales/domain/sale.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reports on the demo business after a busy day: SST, a discount, a
/// refund, a void, a delivery, an invoice, payments and an unpaid expense.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 13, 12, 30);
  final from = DateTime(2026, 12, 1);
  final to = DateTime(2026, 12, 13);
  late ProviderContainer c;
  late AppSession owner;
  late ReportData data;

  Money rm(String v) => Money.parse(v);
  ReportTable report(ReportKind k, {DateTime? start, DateTime? end}) =>
      buildReport(k, data, from: start ?? from, to: end ?? to);
  Money total(ReportKind k, String column) => report(k).totalOf(column)! as Money;

  setUp(() async {
    c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => now)]);
    addTearDown(c.dispose);
    await c.read(sessionProvider.notifier).signInAsDemo(Role.owner);
    owner = c.read(sessionProvider)!;
    await c.read(demoDataProvider.future);

    final menu = await c.read(productRepositoryProvider).products();
    final burger = menu.firstWhere((p) => p.sku == 'BEEF-01');
    final drink = menu.firstWhere((p) => p.sku == 'BEV-01');
    final sales = c.read(salesServiceProvider);

    c.read(taxSettingsProvider.notifier).update(
        const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: true));
    final sold = await sales.completeSale(
      actor: owner,
      items: [SaleItemRequest(burger.id, 3), SaleItemRequest(drink.id, 2)],
      method: PaymentMethod.cash,
      tendered: rm('100'),
      discount: OrderDiscount.percent(Decimal.fromInt(10)),
      idempotencyKey: 's1',
    );
    await sales.refundSale(
        actor: owner, saleId: sold.id, quantities: {1: 1}, reason: 'Cold', idempotencyKey: 'r1');
    final wrong = await sales.completeSale(
        actor: owner, items: [SaleItemRequest(burger.id, 1)], method: PaymentMethod.card, idempotencyKey: 's2');
    await sales.voidSale(actor: owner, saleId: wrong.id, reason: 'Wrong item', idempotencyKey: 'v1');

    final purchasing = c.read(purchasingServiceProvider);
    final po = purchasing.purchaseOrders().single;
    await purchasing.receive(
        actor: owner, purchaseOrderId: po.id, quantities: {1: Decimal.fromInt(100)},
        expiryDates: {1: DateTime(2027)}, idempotencyKey: 'g1');
    final invoice = await purchasing.recordInvoice(
        actor: owner, purchaseOrderId: po.id, reference: 'SFM-1', date: to, amount: rm('230.00'),
        idempotencyKey: 'i1');
    await purchasing.pay(
        actor: owner, invoiceId: invoice.id, amount: rm('100.00'), paidFrom: ExpensePaidFrom.bank, date: to,
        idempotencyKey: 'p1');
    await purchasing.receive(
        actor: owner, purchaseOrderId: po.id, quantities: {1: Decimal.fromInt(40)},
        expiryDates: {1: DateTime(2027)}, idempotencyKey: 'g2');

    final ar = c.read(receivablesServiceProvider);
    await ar.receive(
        actor: owner, invoiceId: ar.invoices().single.id, amount: rm('260.00'), paidTo: ExpensePaidFrom.bank,
        date: to, idempotencyKey: 'c1');

    final expenses = c.read(expenseServiceProvider);
    final rent = (await expenses.categories()).firstWhere((x) => x.name == 'Electricity');
    await expenses.submit(
      actor: owner,
      approveNow: true,
      idempotencyKey: 'e1',
      input: ExpenseInput(
          name: 'Electricity bill', categoryId: rent.id, amount: rm('310.20'), date: to,
          paidFrom: ExpensePaidFrom.unpaid, supplierName: '=TNB, "Shah Alam"', description: ''),
    );
    data = await c.read(reportDataProvider.future);
  });

  test('sales reports agree with each other and with the ledger', () {
    const kinds = [
      ReportKind.salesDaily, ReportKind.salesWeekly, ReportKind.salesMonthly, ReportKind.salesHourly,
      ReportKind.salesByPayment, ReportKind.salesByCashier, ReportKind.productPerformance,
    ];
    final nets = {for (final k in kinds) total(k, 'Net sales')};
    expect(nets, hasLength(1), reason: '$nets');

    final credit = sumMoney(data.customerInvoices.map((i) => i.total - i.tax));
    expect(nets.single + credit, data.books.profitAndLoss(from: from, to: to).netRevenue);
    expect(total(ReportKind.salesDaily, 'Refunds'), greaterThan(Money.zero));
    expect(total(ReportKind.salesDaily, 'Discounts'), greaterThan(Money.zero));
    // The till: net sales, SST and rounding add up to the money taken.
    expect(
        total(ReportKind.salesDaily, 'Net sales') + total(ReportKind.salesDaily, 'SST') +
            total(ReportKind.salesDaily, 'Rounding'),
        total(ReportKind.salesDaily, 'Money taken'));
  });

  test('a narrower range leaves other days out', () {
    final today = report(ReportKind.salesDaily, start: to);
    expect(today.rows, hasLength(2)); // today and the total
    expect(today.totalOf('Net sales'), data.books.profitAndLoss(from: to, to: to).netRevenue);
    expect(report(ReportKind.salesDaily, start: DateTime(2025), end: DateTime(2025, 2)).isEmpty, isTrue);
  });

  test('product cost is what left stock for those sales', () {
    final cost = total(ReportKind.productPerformance, 'Ingredient cost');
    final moved = sumMoney([
      for (final m in data.movements)
        if (m.sourceId != null && data.sales.any((s) => s.id == m.sourceId)) m.cost,
    ]);
    expect(cost, -moved); // the void put everything back
    expect(cost, greaterThan(Money.zero));
  });

  test('inventory, supplier and customer reports agree with the control accounts', () {
    Money balance(Set<String> codes) => sumMoney([
          for (final r in trialBalanceRows(data.books, to))
            if (codes.contains(r.account.code)) r.net,
        ]);
    expect(total(ReportKind.stockValuation, 'Value'), balance({'1300', '1310', '1320'}));
    expect(total(ReportKind.supplierBalances, 'Owed 0–30 days'), rm('130.00'));
    expect(total(ReportKind.supplierPayments, 'Amount'), rm('100.00'));
    expect(total(ReportKind.customerBalances, 'Not due'), balance({'1200'}));
    expect(total(ReportKind.customerPayments, 'Amount'), rm('260.00'));
    // As at the day before, the payment had not been made.
    final before = report(ReportKind.customerBalances, end: DateTime(2026, 12, 12));
    expect(before.totalOf('Not due'), rm('1260.00'));
  });

  test('expense reports count approved expenses only', () {
    final approved = sumMoney(data.expenses.where((e) => e.status == ExpenseStatus.approved).map((e) => e.amount));
    expect(total(ReportKind.expensesByCategory, 'Amount'), approved);
    expect(total(ReportKind.expensesBySupplier, 'Amount'), approved);
    expect(total(ReportKind.expenseList, 'Amount'), approved);
    expect(report(ReportKind.expenseList).rows.any((r) => '${r.cells[2]}'.contains('not counted')), isTrue);
  });

  test('accounting reports balance', () {
    for (final k in [ReportKind.trialBalance, ReportKind.generalJournal]) {
      expect(total(k, 'Debit (RM)'), total(k, 'Credit (RM)'));
    }
    final sheet = report(ReportKind.balanceSheet);
    Object? row(String label) => sheet.rows.lastWhere((r) => r.cells[0] == label).cells[1];
    expect(row('Total assets'), row('Total equity and liabilities'));
    expect(total(ReportKind.profitAndLoss, 'RM'), data.books.profitAndLoss(from: from, to: to).profit);
    expect(total(ReportKind.cashFlow, 'RM'), data.books.cashBalance(asOf: to));
  });

  test('books health passes, explains manual entries and catches a real difference', () async {
    for (final h in checkBooks(data, today: now)) {
      expect(h.passed, isTrue, reason: '${h.title}: ${h.difference}');
    }

    final accounts = {for (final a in data.books.accounts) a.code: a.id};
    final ledger = c.read(accountingServiceProvider);
    await ledger.postManual(
      actor: owner, date: to, description: 'Pay the electricity bill', idempotencyKey: 'm1',
      lines: [
        JournalLineInput(accountId: accounts['2000']!, debit: rm('310.20')),
        JournalLineInput(accountId: accounts['1100']!, credit: rm('310.20')),
      ],
    );
    var checks = checkBooks(await c.read(reportDataProvider.future), today: now);
    final ap = checks.firstWhere((h) => h.title.startsWith('Accounts payable'));
    expect(ap.manual, rm('-310.20'));
    expect(ap.passed, isTrue);

    // A customer invoice missing from the records shows up as a difference.
    checks = checkBooks(
      ReportData(
        books: data.books, sales: data.sales, refunds: data.refunds, expenses: data.expenses,
        ingredients: data.ingredients, movements: data.movements, suppliers: data.suppliers,
        supplierInvoices: data.supplierInvoices, purchaseOrders: data.purchaseOrders,
        customers: data.customers, customerInvoices: const [],
      ),
      today: now,
    );
    final receivable = checks.firstWhere((h) => h.title.startsWith('Accounts receivable'));
    expect(receivable.difference, rm('1000.00'));
    expect(checks.firstWhere((h) => h.title.startsWith('Debits')).passed, isTrue);
  });

  test('every report exports to CSV with the figures on screen, and to PDF', () async {
    for (final k in ReportKind.values) {
      final t = report(k);
      expect(t.isEmpty, isFalse, reason: k.label);
      final lines = const LineSplitter().convert(reportToCsv(t, businessName: 'Demo'));
      expect(lines[4].split(',').length, t.columns.length, reason: k.label);
      final exported = lines[4 + t.rows.length].split(',');
      for (final (i, cell) in t.rows.last.cells.indexed) {
        if (cell is Money) expect(Money.parse(exported[i]), cell, reason: k.label);
      }
      final pdf = await reportToPdf(t, businessName: 'Demo', printedAt: now);
      expect(ascii.decode(pdf.take(5).toList()), '%PDF-', reason: k.label);
    }
  });

  test('CSV quotes text and disarms spreadsheet formulas', () {
    final csv = reportToCsv(report(ReportKind.expensesBySupplier), businessName: 'Demo');
    expect(csv, contains('"\'=TNB, ""Shah Alam""",1,310.20'));
    expect(csvBytes(csv).take(3), [0xEF, 0xBB, 0xBF]);
    expect(reportFileName(report(ReportKind.trialBalance), 'csv'), 'trial-balance-as-at-13-dec-2026.csv');
  });
}
