import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/report/statement_models.dart';
import 'package:upsi_accounting/app/repository/account_repository.dart';
import 'package:upsi_accounting/app/viewmodel/report/period_report_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/year_end_closing_view_model.dart';

import '../model/statement_models_test.dart' show adjustedRows, unadjustedRows;
import 'report_view_models_test.dart' show FakeReportRepository;

const capital = AccountModel(
    id: 'cap', code: '3000', name: 'Capital', type: AccountType.equity, normalBalance: BalanceSide.credit);
const summary = AccountModel(
    id: 'is', code: '3900', name: 'Income Summary', type: AccountType.equity, normalBalance: BalanceSide.credit);
const drawings = AccountModel(
    id: 'dr', code: '3100', name: 'Drawings', type: AccountType.equity, normalBalance: BalanceSide.debit);

class FakeEquityAccounts extends AccountRepository {
  @override
  Future<MyResponse<List<AccountModel>, dynamic>> getAccounts({required String companyId}) async =>
      MyResponse.complete(const [capital, drawings, summary]);
}

FakeReportRepository scenarioRepo() => FakeReportRepository()
  ..rowsFor = (asOf, adj, clo) => asOf.year < 2026 ? const [] : (adj ? adjustedRows : unadjustedRows);

final fy2025 = FiscalYearModel(id: 'fy25', start: DateTime(2025), end: DateTime(2025, 12, 31), isClosed: true);
final fy2026 = FiscalYearModel(id: 'fy26', start: DateTime(2026), end: DateTime(2026, 12, 31));

void main() {
  group('PeriodReportViewModel', () {
    test('picks the current year, adds it if not stored, and builds both reports', () async {
      final repo = scenarioRepo()..fiscalYears = [fy2025];
      final vm = PeriodReportViewModel(
        companyId: 'c1',
        fiscalYearStartMonth: 1,
        today: DateTime(2026, 12, 31),
        repository: repo,
      );

      await vm.start();

      expect(vm.state.years.map((y) => y.start.year), [2026, 2025]); // newest first
      expect(vm.state.year.id, isNull); // not created on the server yet
      expect(vm.state.worksheet?.netIncome, 120000);
      expect(vm.state.statements?.closingCapital, 1040000);
      expect(repo.lastIncludeClosing, isTrue); // last call: opening, everything included
    });

    test('a past year opens at its last day; dates are kept inside the year', () async {
      final repo = scenarioRepo()..fiscalYears = [fy2025, fy2026];
      final vm = PeriodReportViewModel(
        companyId: 'c1',
        fiscalYearStartMonth: 1,
        today: DateTime(2026, 5, 1),
        repository: repo,
      );
      await vm.start();
      expect(vm.state.asOf, DateTime(2026, 5, 1));

      await vm.selectYear(fy2025);
      expect(vm.state.asOf, DateTime(2025, 12, 31));

      await vm.setAsOf(DateTime(2030));
      expect(vm.state.asOf, DateTime(2025, 12, 31));
    });
  });

  group('YearEndClosingViewModel', () {
    test('defaults to the oldest open year and the seeded accounts; previews closing', () async {
      final vm = YearEndClosingViewModel(
        companyId: 'c1',
        reportRepository: scenarioRepo()..fiscalYears = [fy2025, fy2026],
        accountRepository: FakeEquityAccounts(),
      );

      await vm.start();

      expect(vm.state.year?.id, 'fy26');
      expect(vm.state.equityAccounts.map((a) => a.code), ['3000', '3900']); // drawings is not a candidate
      expect(vm.state.capitalAccountId, 'cap');
      expect(vm.state.incomeSummaryAccountId, 'is');
      expect(vm.state.preview?.netIncome, 120000);
      expect(vm.state.canClose, isTrue);
    });

    test('close marks the year closed and leaves nothing open', () async {
      final repo = scenarioRepo()..fiscalYears = [fy2025, fy2026];
      final vm = YearEndClosingViewModel(companyId: 'c1', reportRepository: repo, accountRepository: FakeEquityAccounts());
      await vm.start();

      expect(await vm.close(), isTrue);

      expect(repo.lastClose, ['fy26', 'cap', 'is']);
      expect(vm.state.lastClosed?.id, 'fy26');
      expect(vm.state.year, isNull);
      expect(vm.state.openYears, isEmpty);
      expect(vm.state.canClose, isFalse);
    });

    test('same account for both is refused before calling the server', () async {
      final repo = scenarioRepo()..fiscalYears = [fy2026];
      final vm = YearEndClosingViewModel(companyId: 'c1', reportRepository: repo, accountRepository: FakeEquityAccounts());
      await vm.start();
      vm.setIncomeSummaryAccount('cap');

      expect(vm.state.canClose, isFalse);
      expect(await vm.close(), isFalse);
      expect(repo.lastClose, isNull);
    });

    test('server refusal is published', () async {
      final repo = scenarioRepo()
        ..fiscalYears = [fy2026]
        ..closeResult = MyResponse.error('Post or delete the drafts first');
      final vm = YearEndClosingViewModel(companyId: 'c1', reportRepository: repo, accountRepository: FakeEquityAccounts());
      await vm.start();

      expect(await vm.close(), isFalse);
      expect(vm.response.status, ResponseStatus.ERROR);
      expect(vm.state.year?.id, 'fy26');
    });

    test('no stored open year means nothing to close', () async {
      final vm = YearEndClosingViewModel(
        companyId: 'c1',
        reportRepository: scenarioRepo()..fiscalYears = [fy2025],
        accountRepository: FakeEquityAccounts(),
      );
      await vm.start();
      expect(vm.state.year, isNull);
    });
  });
}
