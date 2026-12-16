import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/network/error_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/report/report_models.dart';
import 'package:upsi_accounting/app/model/report/statement_models.dart';
import 'package:upsi_accounting/app/repository/journal_repository.dart';
import 'package:upsi_accounting/app/repository/report_repository.dart';
import 'package:upsi_accounting/app/viewmodel/dashboard/dashboard_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/ledger_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/trial_balance_view_model.dart';

import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import 'inventory_view_models_test.dart' show FakeInventoryRepository;
import 'journal_view_models_test.dart' show FakeJournalRepository, entry;

TrialBalanceRow tbRow(String code, AccountType type, int balance,
        {BalanceSide? side, AccountSubtype? subtype, bool isCash = false}) =>
    TrialBalanceRow(
      accountId: 'acc-$code',
      code: code,
      name: 'Account $code',
      type: type,
      subtype: subtype,
      isCash: isCash,
      normalBalance: side ?? type.normalBalance,
      totalDebit: balance > 0 ? balance : 0,
      totalCredit: balance < 0 ? -balance : 0,
      balance: balance,
    );

/// Owner put in 10,000 cash; bought 2,000 equipment on credit; earned 1,500
/// service revenue in cash; paid 400 rent; drew 300. Balances in sen.
final sampleRows = [
  tbRow('1000', AccountType.asset, 1080000, isCash: true), // cash 10,000 + 1,500 − 400 − 300
  tbRow('1500', AccountType.asset, 200000),
  tbRow('2000', AccountType.liability, -200000),
  tbRow('3000', AccountType.equity, -1000000),
  tbRow('3100', AccountType.equity, 30000, side: BalanceSide.debit), // drawings
  tbRow('4100', AccountType.revenue, -150000),
  tbRow('6100', AccountType.expense, 40000),
];

class FakeReportRepository extends ReportRepository {
  MyResponse<TrialBalanceModel, dynamic>? tbResult;

  /// Rows by (includeAdjusting, includeClosing), when the test needs them to differ.
  List<TrialBalanceRow> Function(DateTime asOf, bool includeAdjusting, bool includeClosing)? rowsFor;
  List<FiscalYearModel> fiscalYears = const [];
  MyResponse<int, dynamic> closeResult = MyResponse.complete(120000);
  List<String>? lastClose;
  MyResponse<LedgerModel, dynamic> ledgerResult = MyResponse.complete(const LedgerModel(
    openingBalance: 5000,
    closingBalance: 7000,
    lines: [],
  ));
  bool? lastIncludeAdjusting;
  bool? lastIncludeClosing;
  (String, DateTime, DateTime)? lastLedgerQuery;

  @override
  Future<MyResponse<TrialBalanceModel, dynamic>> getTrialBalance({
    required String companyId,
    required DateTime asOf,
    bool includeAdjusting = true,
    bool includeClosing = true,
  }) async {
    lastIncludeAdjusting = includeAdjusting;
    lastIncludeClosing = includeClosing;
    final rows = rowsFor?.call(asOf, includeAdjusting, includeClosing);
    return tbResult ?? MyResponse.complete(TrialBalanceModel(asOf: asOf, rows: rows ?? sampleRows));
  }

  @override
  Future<MyResponse<List<FiscalYearModel>, dynamic>> getFiscalYears({required String companyId}) async =>
      MyResponse.complete(fiscalYears);

  MyResponse<CashFlowStatement, dynamic>? cashFlowResult;

  /// Rows per (from, to) for period_activity; sampleRows by default.
  List<TrialBalanceRow> Function(DateTime from, DateTime to)? activityFor;
  final List<(DateTime, DateTime)> activityQueries = [];

  @override
  Future<MyResponse<PeriodActivityModel, dynamic>> getPeriodActivity({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async {
    activityQueries.add((from, to));
    return MyResponse.complete(PeriodActivityModel(from: from, to: to, rows: activityFor?.call(from, to) ?? sampleRows));
  }

  @override
  Future<MyResponse<CashFlowStatement, dynamic>> getCashFlow({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async =>
      cashFlowResult ??
      MyResponse.complete(CashFlowStatement(from: from, to: to, openingCash: 0, closingCash: 0, lines: const []));

  @override
  Future<MyResponse<int, dynamic>> closeFiscalYear({
    required String companyId,
    required String fiscalYearId,
    required String capitalAccountId,
    required String incomeSummaryAccountId,
  }) async {
    lastClose = [fiscalYearId, capitalAccountId, incomeSummaryAccountId];
    return closeResult;
  }

  @override
  Future<MyResponse<LedgerModel, dynamic>> getLedger({
    required String accountId,
    required DateTime from,
    required DateTime to,
  }) async {
    lastLedgerQuery = (accountId, from, to);
    return ledgerResult;
  }
}

void main() {
  group('TrialBalanceModel', () {
    final tb = TrialBalanceModel(asOf: DateTime(2026, 12, 31), rows: sampleRows);

    test('columns and totals agree', () {
      expect(tb.totalDebit, 1080000 + 200000 + 30000 + 40000);
      expect(tb.totalCredit, 200000 + 1000000 + 150000);
      expect(tb.isBalanced, isTrue);
    });

    test('totals by type are positive on the normal side; drawings reduce equity', () {
      expect(tb.assets, 1280000);
      expect(tb.liabilities, 200000);
      expect(tb.equity, 970000);
      expect(tb.revenue, 150000);
      expect(tb.expenses, 40000);
      expect(tb.netIncome, 110000);
      expect(tb.assets, tb.liabilities + tb.equity + tb.netIncome);
    });

    test('flags balances on the wrong side', () {
      expect(tbRow('1000', AccountType.asset, -100).isAbnormal, isTrue);
      expect(sampleRows[4].isAbnormal, isFalse); // drawings is a debit-normal contra
    });

    test('parses RPC rows', () {
      final row = TrialBalanceRow.fromJson({
        'account_id': 'a',
        'code': '2000',
        'name': 'Accounts Payable',
        'type': 'liability',
        'normal_balance': 'credit',
        'total_debit': 100,
        'total_credit': 350.5,
        'balance': -250.5,
      })!;
      expect(row.creditColumn, 25050);
      expect(row.debitColumn, 0);
    });

    test('ledger json', () {
      final ledger = LedgerModel.fromJson({
        'opening_balance': 100,
        'closing_balance': 160.25,
        'lines': [
          {
            'entry_id': 'e1',
            'entry_no': 4,
            'entry_date': '2026-03-01',
            'description': 'Sale',
            'entry_type': 'general',
            'debit': 60.25,
            'credit': 0,
            'balance': 160.25,
          },
          {'entry_no': null}, // malformed rows are skipped
        ],
      });
      expect(ledger.openingBalance, 10000);
      expect(ledger.lines.single.balance, 16025);
      expect(ledger.periodDebit, 6025);
    });
  });

  group('TrialBalanceViewModel', () {
    test('loads, toggles unadjusted and hides zero rows', () async {
      final repo = FakeReportRepository()
        ..tbResult = MyResponse.complete(TrialBalanceModel(
          asOf: DateTime(2026, 12, 31),
          rows: [...sampleRows, tbRow('1100', AccountType.asset, 0)],
        ));
      final vm = TrialBalanceViewModel(companyId: 'c1', repository: repo, asOf: DateTime(2026, 12, 31, 10));

      await vm.load();
      expect(vm.state.asOf, DateTime(2026, 12, 31));
      expect(vm.state.visibleRows, hasLength(sampleRows.length));

      vm.setHideZero(false);
      expect(vm.state.visibleRows, hasLength(sampleRows.length + 1));

      await vm.setMode(TrialBalanceMode.unadjusted);
      expect(repo.lastIncludeAdjusting, isFalse);
      expect(repo.lastIncludeClosing, isFalse);

      await vm.setMode(TrialBalanceMode.postClosing);
      expect(repo.lastIncludeAdjusting, isTrue);
      expect(repo.lastIncludeClosing, isTrue);
    });

    test('errors reach the page; expired session is urgent', () async {
      final repo = FakeReportRepository()
        ..tbResult = MyResponse.error(const PostgrestException(message: 'JWT expired', code: 'PGRST303'));
      final vm = TrialBalanceViewModel(companyId: 'c1', repository: repo);

      await vm.load();

      expect(vm.state.isLoading, isFalse);
      expect(vm.urgentError.code, HttpErrorCode.unauthorized);
    });
  });

  group('LedgerViewModel', () {
    test('defaults to the current fiscal year and loads a preselected account', () async {
      final reports = FakeReportRepository();
      final vm = LedgerViewModel(
        companyId: 'c1',
        fiscalYearStartMonth: 7,
        accountId: '1',
        today: DateTime(2026, 3, 15),
        accountRepository: FakeAccountRepository(),
        reportRepository: reports,
      );

      await vm.start();

      expect(vm.state.from, DateTime(2025, 7));
      expect(vm.state.to, DateTime(2026, 3, 15));
      expect(vm.state.account?.code, '1000');
      expect(reports.lastLedgerQuery?.$1, '1');
      expect(vm.state.ledger?.closingBalance, 7000);
    });

    test('no account means no ledger request; swapping dates is tolerated', () async {
      final reports = FakeReportRepository();
      final vm = LedgerViewModel(
        companyId: 'c1',
        fiscalYearStartMonth: 1,
        today: DateTime(2026, 6, 1),
        accountRepository: FakeAccountRepository(),
        reportRepository: reports,
      );
      await vm.start();
      expect(reports.lastLedgerQuery, isNull);

      await vm.selectAccount('2');
      await vm.setRange(DateTime(2026, 5, 31), DateTime(2026, 1, 1));
      expect(vm.state.from, DateTime(2026, 1, 1));
      expect(vm.state.to, DateTime(2026, 5, 31));
      expect(reports.lastLedgerQuery?.$1, '2');
    });
  });

  group('DashboardViewModel', () {
    test('figures come from the trial balance; recent list is capped', () async {
      final journal = FakeJournalRepository()
        ..pageOne = [for (var i = 0; i < 8; i++) entry('e$i', no: i + 1)];
      final reports = FakeReportRepository()
        ..activityFor = (from, to) => from == to && from == DateTime(2026, 12, 15)
            ? [tbRow('4000', AccountType.revenue, -42500), tbRow('1000', AccountType.asset, 42500, isCash: true)]
            : from == to
                ? [tbRow('4000', AccountType.revenue, -30000)]
                : [
                    tbRow('4000', AccountType.revenue, -500000),
                    tbRow('4020', AccountType.revenue, 10000, subtype: AccountSubtype.salesContra),
                    tbRow('5000', AccountType.expense, 180000, subtype: AccountSubtype.costOfSales),
                    tbRow('6100', AccountType.expense, 80000),
                  ];
      final vm = DashboardViewModel(
        companyId: () => 'c1',
        reportRepository: reports,
        journalRepository: journal,
        inventoryRepository: FakeInventoryRepository(),
        clock: () => DateTime(2026, 12, 15, 9, 30),
      );

      await vm.load();

      // Today, yesterday, and the month so far.
      expect(reports.activityQueries, [
        (DateTime(2026, 12, 15), DateTime(2026, 12, 15)),
        (DateTime(2026, 12, 14), DateTime(2026, 12, 14)),
        (DateTime(2026, 12), DateTime(2026, 12, 15)),
      ]);
      expect(vm.state.salesToday, 42500);
      expect(vm.state.salesYesterday, 30000);
      expect(vm.state.month?.netSales, 490000);
      expect(vm.state.month?.grossProfit, 310000);
      expect(vm.state.month?.profit, 230000);
      expect(vm.state.today?.cashIn, 42500);
      expect(vm.state.cashTotal, 1080000);
      expect(vm.state.cashAccounts.map((r) => r.code), ['1000']);
      expect(vm.state.netIncome, 110000);
      expect(vm.state.lowStock.map((i) => i.id), ['patty', 'box']);
      expect(vm.state.assets, 1280000);
      expect(vm.state.equationHolds, isTrue);
      expect(vm.state.recentEntries, hasLength(DashboardViewModel.recentCount));
      expect(vm.state.lastUpdated, isNotNull);
    });

    test('a failure is published; reset clears everything', () async {
      final vm = DashboardViewModel(
        companyId: () => 'c1',
        reportRepository: FakeReportRepository()..tbResult = MyResponse.error('boom'),
        journalRepository: FakeJournalRepository(),
        inventoryRepository: FakeInventoryRepository(),
      );

      await vm.load();
      expect(vm.response.status, ResponseStatus.ERROR);
      expect(vm.state.isLoading, isFalse);

      vm.reset();
      expect(vm.state.trialBalance, isNull);
      expect(vm.response.status, ResponseStatus.INITIAL);
    });

    test('without a company it reports instead of querying', () async {
      final vm = DashboardViewModel(
        companyId: () => null,
        reportRepository: FakeReportRepository(),
        journalRepository: JournalRepository(),
      );
      await vm.load();
      expect(vm.response.status, ResponseStatus.ERROR);
    });
  });
}
