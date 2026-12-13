import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/application/ledger_providers.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/accounting/domain/journal.dart';
import 'package:eazy_accounting/features/accounting/domain/statements.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money(Decimal.parse(v));

void main() {
  group('statements from a small set of books', () {
    late InMemoryLedgerRepository ledger;
    var n = 0;

    Future<void> post(DateTime date, String description, Map<String, String> lines,
        {JournalSource source = JournalSource.manual}) async {
      // Positive = debit, negative = credit.
      await ledger.post(
        JournalDraft(date: date, description: description, source: source, lines: [
          for (final e in lines.entries)
            JournalLineInput(
              accountId: (await ledger.accountByCode(e.key)).id,
              debit: e.value.startsWith('-') ? Money.zero : rm(e.value),
              credit: e.value.startsWith('-') ? rm(e.value.substring(1)) : Money.zero,
            ),
        ]),
        idempotencyKey: 'k${n++}',
        actorId: 'owner',
      );
    }

    Future<Books> books() async => Books(await ledger.accounts(), await ledger.entries());

    setUp(() async {
      ledger = InMemoryLedgerRepository(audit: InMemoryAuditLog());
      // November: capital and a loan, equipment, a sale and rent.
      await post(DateTime(2026, 11, 1), 'Capital', {'1100': '50000.00', '3000': '-50000.00'});
      await post(DateTime(2026, 11, 2), 'Loan', {'1100': '10000.00', '2600': '-10000.00'});
      await post(DateTime(2026, 11, 3), 'Fryer', {'1500': '8000.00', '1100': '-8000.00'});
      await post(DateTime(2026, 11, 10), 'Sales',
          {'1000': '1060.00', '4000': '-1000.00', '2200': '-60.00'});
      await post(DateTime(2026, 11, 30), 'Rent', {'6000': '3000.00', '1100': '-3000.00'});
      // December.
      await post(DateTime(2026, 12, 1), 'Stock', {'1300': '500.00', '2000': '-500.00'});
      await post(DateTime(2026, 12, 5), 'Sales', {
        '1000': '2120.00', '4000': '-2000.00', '2200': '-120.00', '5000': '400.00', '1300': '-400.00',
      });
      await post(DateTime(2026, 12, 6), 'Refund', {'4900': '100.00', '1000': '-100.00'});
      await post(DateTime(2026, 12, 7), 'Pay supplier', {'2000': '500.00', '1100': '-500.00'});
      await post(DateTime(2026, 12, 8), 'Wages', {'6210': '900.00', '1000': '-900.00'});
      await post(DateTime(2026, 12, 9), 'Owner took cash', {'3100': '200.00', '1000': '-200.00'});
      await post(DateTime(2026, 12, 10), 'Depreciation', {'6900': '100.00', '1590': '-100.00'});
      await post(DateTime(2026, 12, 11), 'Interest', {'7100': '50.00', '1100': '-50.00'});
      await post(DateTime(2026, 12, 12), 'Cash to bank', {'1100': '1000.00', '1000': '-1000.00'});
    });

    final decFrom = DateTime(2026, 12, 1);
    final decTo = DateTime(2026, 12, 31);

    test('profit or loss follows the study guide layout', () async {
      final pl = (await books()).profitAndLoss(from: decFrom, to: decTo);
      expect(pl.revenue.total, rm('2000.00'));
      expect(pl.returns.total, rm('100.00'));
      expect(pl.netRevenue, rm('1900.00'));
      expect(pl.costOfSales.total, rm('400.00'));
      expect(pl.grossProfit, rm('1500.00'));
      expect(pl.expenses.total, rm('1050.00'));
      expect(pl.profit, rm('450.00'));
    });

    test('the balance sheet balances and shows profit and drawings in equity', () async {
      final bs = (await books()).balanceSheet(asOf: decTo);
      expect(bs.nonCurrentAssets.total, rm('8000.00'));
      expect(bs.accumulatedDepreciation, rm('100.00'));
      expect(bs.equity.total, rm('50000.00'));
      expect(bs.profit, rm('-2000.00') + rm('450.00'), reason: 'November lost 2000, December made 450');
      expect(bs.drawings, rm('200.00'));
      expect(bs.totalAssets, bs.totalEquity + bs.totalLiabilities);
      expect(bs.isBalanced, isTrue);
    });

    test('changes in equity runs from opening to the balance sheet figure', () async {
      final b = await books();
      final ce = b.equityChanges(from: decFrom, to: decTo);
      expect(ce.opening, rm('48000.00'));
      expect(ce.capitalIntroduced, Money.zero);
      expect(ce.profit, rm('450.00'));
      expect(ce.drawings, rm('200.00'));
      expect(ce.closing, rm('48250.00'));
      expect(ce.closing, b.balanceSheet(asOf: decTo).totalEquity);
    });

    test('cash flow (direct) reconciles to the cash and bank ledger', () async {
      final b = await books();
      final cf = b.cashFlow(from: decFrom, to: decTo);
      expect(cf.opening, rm('50060.00'));
      expect(cf.receivedFromCustomers, rm('2020.00'));
      expect(cf.paidToSuppliers, rm('-500.00'));
      expect(cf.paidToEmployees, rm('-900.00'));
      expect(cf.financing.total, rm('-250.00'), reason: 'drawings 200 and interest 50');
      expect(cf.closing, cf.opening + cf.netChange);
      expect(cf.closing, b.cashBalance(asOf: decTo));
      expect(cf.closing, rm('50430.00'));
      final nov = b.cashFlow(from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 30));
      expect(nov.investing.total, rm('-8000.00'));
      expect(nov.financing.total, rm('60000.00'));
    });

    test('general ledger has an opening balance and a running balance', () async {
      final b = await books();
      final cash = await ledger.accountByCode('1000');
      final gl = b.generalLedger(cash, from: decFrom, to: decTo);
      expect(gl.opening, rm('1060.00'));
      expect(gl.rows.map((r) => r.balance), [
        rm('3180.00'), rm('3080.00'), rm('2180.00'), rm('1980.00'), rm('980.00'),
      ]);
      expect(gl.rows[1].particulars, '4900 Sales Returns and Allowances');
      expect(gl.closing, rm('980.00'));
    });

    test('a year-end closing entry does not change the statements', () async {
      final before = (await books()).balanceSheet(asOf: decTo);
      final pl = (await books()).profitAndLoss(from: DateTime(2026, 1, 1), to: decTo);
      final lines = <String, String>{};
      for (final bal in await ledger.balances(asOf: decTo)) {
        final t = bal.account.code[0];
        if ((t == '4' || t == '5' || t == '6' || t == '7') && !bal.net.isZero) {
          final v = -bal.net;
          lines[bal.account.code] = v.isNegative ? '-${(-v).toApi()}' : v.toApi();
        }
      }
      final p = pl.profit;
      lines['3200'] = p.isNegative ? p.toApi().replaceFirst('-', '') : '-${p.toApi()}';
      await post(decTo, 'Close the year', lines, source: JournalSource.closing);

      final b = await books();
      expect(b.profitAndLoss(from: DateTime(2026, 1, 1), to: decTo).profit, pl.profit);
      final after = b.balanceSheet(asOf: decTo);
      expect(after.totalEquity, before.totalEquity);
      expect(after.profit, Money.zero);
      expect(b.equityChanges(from: decFrom, to: decTo).closing, after.totalEquity);
    });
  });

  test('done when: the demo month reconciles', () async {
    final today = DateTime(2026, 12, 13, 12);
    final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => today)]);
    addTearDown(c.dispose);
    await c.read(demoDataProvider.future);
    final ledger = c.read(ledgerRepositoryProvider);
    final b = Books(await ledger.accounts(), await ledger.entries());
    final from = DateTime(2026, 12, 1);
    final to = dateOnly(today);

    final pl = b.profitAndLoss(from: from, to: to);
    final bs = b.balanceSheet(asOf: to);
    final ce = b.equityChanges(from: from, to: to);
    final cf = b.cashFlow(from: from, to: to);

    expect(pl.revenue.total.isZero, isFalse, reason: 'the demo has sales');
    expect(ce.profit, pl.profit);
    expect(ce.closing - ce.opening - ce.capitalIntroduced + ce.drawings - ce.otherMovements, pl.profit,
        reason: 'profit equals the movement in equity, after capital and drawings');
    expect(ce.closing, bs.totalEquity);
    expect(bs.isBalanced, isTrue);
    expect(cf.closing, b.cashBalance(asOf: to));
    final cashAndBank = [
      for (final bal in await ledger.balances(asOf: to))
        if (bal.account.cashFlowCategory.name == 'cash') bal.net,
    ].fold(Money.zero, (a, x) => a + x);
    expect(cf.closing, cashAndBank);
  });
}
