import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/model/report/report_models.dart';
import 'package:upsi_accounting/app/model/report/statement_models.dart';

import '../viewmodel/report_view_models_test.dart' show tbRow;

/// FY2026 of the closing smoke test (RM, ×100 for sen):
/// capital 10,000; service revenue 3,000; sales returns 200; rent 1,200;
/// supplies bought 500; drawings 800; adjusting: supplies used 300,
/// depreciation 100. Net profit 1,200; capital after closing 10,400.
final unadjustedRows = [
  tbRow('1000', AccountType.asset, 1030000),
  tbRow('1300', AccountType.asset, 50000),
  tbRow('3000', AccountType.equity, -1000000),
  tbRow('3100', AccountType.equity, 80000, side: BalanceSide.debit, subtype: AccountSubtype.drawings),
  tbRow('4010', AccountType.revenue, 20000, side: BalanceSide.debit, subtype: AccountSubtype.salesContra),
  tbRow('4100', AccountType.revenue, -300000),
  tbRow('6100', AccountType.expense, 120000),
];
final adjustedRows = [
  tbRow('1000', AccountType.asset, 1030000),
  tbRow('1300', AccountType.asset, 20000),
  tbRow('1510', AccountType.asset, -10000, side: BalanceSide.credit, subtype: AccountSubtype.nonCurrentAsset),
  tbRow('3000', AccountType.equity, -1000000),
  tbRow('3100', AccountType.equity, 80000, side: BalanceSide.debit, subtype: AccountSubtype.drawings),
  tbRow('4010', AccountType.revenue, 20000, side: BalanceSide.debit, subtype: AccountSubtype.salesContra),
  tbRow('4100', AccountType.revenue, -300000),
  tbRow('6100', AccountType.expense, 120000),
  tbRow('6300', AccountType.expense, 30000),
  tbRow('6500', AccountType.expense, 10000),
];
final yearEnd = DateTime(2026, 12, 31);
TrialBalanceModel tb(List<TrialBalanceRow> rows, [DateTime? asOf]) => TrialBalanceModel(asOf: asOf ?? yearEnd, rows: rows);

void main() {
  group('WorksheetModel', () {
    final ws = WorksheetModel(unadjusted: tb(unadjustedRows), adjusted: tb(adjustedRows));

    test('every column pair agrees', () {
      expect(ws.trialBalanceTotal, (1300000, 1300000));
      expect(ws.adjustmentsTotal, (40000, 40000));
      expect(ws.adjustedTotal, (1310000, 1310000));
      expect(ws.incomeStatementTotal, (180000, 300000));
      expect(ws.netIncome, 120000);
      expect(ws.balanceSheetTotal, (1130000, 1010000));
      expect(ws.balances, isTrue);
    });

    test('rows sit in the right columns', () {
      final supplies = ws.rows.firstWhere((r) => r.code == '1300');
      expect(supplies.trialBalance, (50000, 0));
      expect(supplies.adjustments, (0, 30000));
      expect(supplies.balanceSheet, (20000, 0));
      expect(supplies.incomeStatement, (0, 0));

      final depreciation = ws.rows.firstWhere((r) => r.code == '6500');
      expect(depreciation.trialBalance, (0, 0)); // only appears after adjusting
      expect(depreciation.incomeStatement, (10000, 0));
      expect(ws.rows.map((r) => r.code), orderedEquals([...ws.rows.map((r) => r.code)]..sort()));
    });
  });

  group('FinancialStatements', () {
    final s = FinancialStatements(adjusted: tb(adjustedRows), opening: tb(const [], DateTime(2025, 12, 31)));

    test('profit or loss: sales less returns is net revenue', () {
      expect(s.sales.map((l) => (l.code, l.amount)), [('4100', 300000)]);
      expect(s.salesDeductions.map((l) => (l.code, l.amount)), [('4010', -20000)]);
      expect(s.netRevenue, 280000);
      expect(s.totalCostOfSales, 0);
      expect(s.grossProfit, 280000);
      expect(s.totalExpenses, 160000);
      expect(s.netIncome, 120000);
      expect(s.totalRevenue, 280000);
      expect(s.totalCostsAndExpenses, 160000);
    });

    test('changes in equity: opening + introduced + profit − drawings', () {
      expect(s.openingCapital, 0);
      expect(s.capitalIntroduced, 1000000);
      expect(s.drawings, 80000);
      expect(s.closingCapital, 1040000);
    });

    test('financial position balances; contra assets are negative', () {
      expect(s.nonCurrentAssets.single.amount, -10000);
      expect(s.currentAssets.map((l) => l.code), ['1000', '1300']);
      expect(s.totalNonCurrentAssets, -10000);
      expect(s.totalCurrentAssets, 1050000);
      expect(s.totalAssets, 1040000);
      expect(s.totalLiabilities, 0);
      expect(s.totalLiabilitiesAndEquity, 1040000);
      expect(s.balances, isTrue);
    });

    test('second year: closed capital is opening, not introduced', () {
      // After closing FY2026: capital 10,400 Cr, nothing else in equity.
      final opening = tb([tbRow('1000', AccountType.asset, 1040000), tbRow('3000', AccountType.equity, -1040000)],
          DateTime(2026, 12, 31));
      final adjusted = tb([
        tbRow('1000', AccountType.asset, 1090000),
        tbRow('3000', AccountType.equity, -1040000),
        tbRow('4100', AccountType.revenue, -50000),
      ], DateTime(2027, 6, 30));
      final y2 = FinancialStatements(adjusted: adjusted, opening: opening);
      expect(y2.openingCapital, 1040000);
      expect(y2.capitalIntroduced, 0);
      expect(y2.closingCapital, 1090000);
      expect(y2.balances, isTrue);
    });
  });

  group('FinancialStatements (burger shop)', () {
    // Sales 5,000 less discounts 100; cost of sales 1,800; other income 50;
    // rent 800, interest 40. Kitchen equipment 3,000 less acc. dep. 300;
    // inventory 700, cash 6,210; payables 600, bank loan 2,000; capital 5,000.
    final rows = [
      tbRow('1000', AccountType.asset, 621000, isCash: true), // after profit 2,010
      tbRow('1300', AccountType.asset, 70000),
      tbRow('1500', AccountType.asset, 300000, subtype: AccountSubtype.nonCurrentAsset),
      tbRow('1510', AccountType.asset, -30000, side: BalanceSide.credit, subtype: AccountSubtype.nonCurrentAsset),
      tbRow('2000', AccountType.liability, -60000),
      tbRow('2500', AccountType.liability, -200000, subtype: AccountSubtype.nonCurrentLiability),
      tbRow('3000', AccountType.equity, -500000),
      tbRow('4000', AccountType.revenue, -500000),
      tbRow('4020', AccountType.revenue, 10000, side: BalanceSide.debit, subtype: AccountSubtype.salesContra),
      tbRow('4990', AccountType.revenue, -5000, subtype: AccountSubtype.otherIncome),
      tbRow('5000', AccountType.expense, 180000, subtype: AccountSubtype.costOfSales),
      tbRow('6100', AccountType.expense, 80000),
      tbRow('6900', AccountType.expense, 30000),
      tbRow('8000', AccountType.expense, 4000, subtype: AccountSubtype.financeCost),
    ];
    final s = FinancialStatements(adjusted: tb(rows), opening: tb(const [], DateTime(2025, 12, 31)));

    test('gross profit, other income and expenses', () {
      expect(s.netRevenue, 490000);
      expect(s.totalCostOfSales, 180000);
      expect(s.grossProfit, 310000);
      expect(s.totalOtherIncome, 5000);
      expect(s.expenses.map((l) => l.code), ['6100', '6900', '8000']);
      expect(s.totalExpenses, 114000);
      expect(s.netIncome, 201000);
    });

    test('current and non-current split; balances', () {
      expect(s.totalNonCurrentAssets, 270000);
      expect(s.totalCurrentAssets, 691000);
      expect(s.totalNonCurrentLiabilities, 200000);
      expect(s.totalCurrentLiabilities, 60000);
      expect(s.capitalBeforeProfit, 500000);
      expect(s.closingCapital, 701000);
      expect(s.balances, isTrue);
    });
  });

  group('CashFlowStatement', () {
    // The migration scenario: capital 10,000 into bank; equipment 3,000;
    // cash sales 500; rent 800; electricity 120 half on account.
    final c = CashFlowStatement.fromJson({
      'opening_cash': 0,
      'closing_cash': 6640,
      'lines': [
        {'account_id': 'k', 'code': '1500', 'name': 'Kitchen Equipment', 'subtype': 'non_current_asset', 'activity': 'investing', 'amount': -3000},
        {'account_id': 'a', 'code': '2100', 'name': 'Accrued Expenses', 'subtype': 'current_liability', 'activity': 'operating', 'amount': 60},
        {'account_id': 'c', 'code': '3000', 'name': 'Capital', 'subtype': 'capital', 'activity': 'financing', 'amount': 10000},
        {'account_id': 's', 'code': '4000', 'name': 'Sales', 'subtype': 'sales', 'activity': 'operating', 'amount': 500},
        {'account_id': 'r', 'code': '6100', 'name': 'Rent', 'subtype': 'operating_expense', 'activity': 'operating', 'amount': -800},
        {'account_id': 'e', 'code': '6200', 'name': 'Electricity', 'subtype': 'operating_expense', 'activity': 'operating', 'amount': -120},
        {'account_id': 'i', 'code': '8000', 'name': 'Interest', 'subtype': 'finance_cost', 'activity': 'operating', 'amount': -20},
      ],
    }, from: DateTime(2026), to: yearEnd);

    test('direct-method operating lines', () {
      expect(c.receivedFromCustomers, 50000);
      expect(c.paidToSuppliersAndEmployees, -86000);
      expect(c.otherOperating, -2000);
      expect(c.netOperating, -38000);
    });

    test('investing and financing per account; reconciles to the ledger', () {
      expect(c.investingLines.map((l) => l.name), ['Kitchen Equipment']);
      expect(c.netInvesting, -300000);
      expect(c.netFinancing, 1000000);
      expect(c.netChange, 662000);
      // The extra interest line (−20) isn't in the ledger's 6,640 closing cash.
      expect(c.reconciles, isFalse);
      final withoutInterest = CashFlowStatement(
        from: c.from,
        to: c.to,
        openingCash: 0,
        closingCash: 664000,
        lines: [...c.investingLines, ...c.financingLines],
      );
      expect(withoutInterest.netChange, 700000);
      expect(withoutInterest.reconciles, isFalse);
    });
  });

  group('TAccountModel', () {
    TAccountModel t(LedgerModel l) => TAccountModel.fromLedger(l,
        from: DateTime(2026, 12),
        to: DateTime(2026, 12, 31),
        balanceBd: 'b/d',
        balanceCd: 'c/d',
        sundries: 'Sundries',
        folio: (n) => 'JE-$n');
    LedgerLine line(int no, int dr, int cr, List<String> contra) => LedgerLine(
          entryId: 'e$no',
          entryNo: no,
          date: DateTime(2026, 12, no),
          description: 'Entry $no',
          type: EntryType.general,
          debit: dr,
          credit: cr,
          balance: 0,
          contraAccounts: contra,
        );

    test('debit balance: c/d on the credit side, sides agree, b/d on debit', () {
      final m = t(LedgerModel(openingBalance: 1000, closingBalance: 1300, lines: [
        line(1, 500, 0, ['Sales']),
        line(2, 0, 200, ['Rent Expense', 'Accrued Expenses']),
      ]));
      expect(m.debits.map((i) => (i.particulars, i.amount)), [('b/d', 1000), ('Sales', 500)]);
      expect(m.credits.map((i) => (i.particulars, i.amount, i.folio)),
          [('Sundries', 200, 'JE-2'), ('c/d', 1300, null)]);
      expect(m.total, 1500);
      expect(m.credits.fold(0, (s, i) => s + i.amount), m.total);
      final (onDebit, bd) = m.broughtDown;
      expect(onDebit, isTrue);
      expect(bd?.amount, 1300);
      expect(bd?.date, DateTime(2027, 1, 1));
    });

    test('credit balance and nil balance', () {
      final credit = t(LedgerModel(openingBalance: 0, closingBalance: -400, lines: [line(1, 0, 400, ['Bank'])]));
      expect(credit.debits.single.particulars, 'c/d');
      expect(credit.total, 400);
      expect(credit.broughtDown.$1, isFalse);

      final nil = t(LedgerModel(openingBalance: 0, closingBalance: 0, lines: [
        line(1, 100, 0, []),
        line(2, 0, 100, ['Cash']),
      ]));
      expect(nil.debits.single.particulars, 'Entry 1'); // no contra → description
      expect(nil.broughtDown.$2, isNull);
    });
  });

  group('FiscalYearModel', () {
    test('containing() follows the start month', () {
      final july = FiscalYearModel.containing(DateTime(2026, 3, 15), 7);
      expect(july.start, DateTime(2025, 7));
      expect(july.end, DateTime(2026, 6, 30));
      final jan = FiscalYearModel.containing(DateTime(2026, 3, 15), 1);
      expect(jan.end, DateTime(2026, 12, 31));
      expect(jan.contains(DateTime(2026, 12, 31)), isTrue);
      expect(jan.contains(DateTime(2027, 1, 1)), isFalse);
    });

    test('parses a row', () {
      final y = FiscalYearModel.fromJson({
        'id': 'fy1',
        'start_date': '2026-01-01',
        'end_date': '2026-12-31',
        'is_closed': true,
        'closed_at': '2027-01-05T10:00:00+00:00',
      })!;
      expect(y.isClosed, isTrue);
      expect(y.closedAt, isNotNull);
    });
  });
}
