import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/my_response.dart';
import '../../model/report/statement_models.dart';
import '../../repository/account_repository.dart';
import '../../repository/report_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'year_end_closing_state.dart';

/// Close a fiscal year: preview what the closing entries will do, choose
/// the Capital and Income Summary accounts, then close. Owned by the page.
class YearEndClosingViewModel extends BaseViewModel {
  YearEndClosingViewModel({
    required this.companyId,
    ReportRepository? reportRepository,
    AccountRepository? accountRepository,
  })  : _reports = reportRepository ?? ReportRepository(),
        _accounts = accountRepository ?? AccountRepository();

  /// Default codes in the seeded chart of accounts.
  static const String capitalCode = '3000';
  static const String incomeSummaryCode = '3900';

  final String companyId;
  final ReportRepository _reports;
  final AccountRepository _accounts;

  YearEndClosingState _state = const YearEndClosingState();
  YearEndClosingState get state => _state;

  void _updateState(YearEndClosingState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Years and accounts; selects the oldest open year (years close in order).
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final (years, accounts) = await (
      _reports.getFiscalYears(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
    ).wait;
    if (!years.isComplete || !accounts.isComplete) {
      _state = _state.copyWith(isLoading: false);
      notify(years.isComplete ? accounts : years);
      return;
    }

    final all = years.data ?? const <FiscalYearModel>[];
    final equity = (accounts.data ?? const <AccountModel>[])
        .where((a) => a.type == AccountType.equity && a.normalBalance == BalanceSide.credit)
        .toList();
    String? idFor(String code) {
      for (final a in equity) {
        if (a.code == code) return a.id;
      }
      return null;
    }

    final open = all.where((y) => !y.isClosed && y.id != null).toList();
    _state = _state.copyWith(
      years: all,
      year: open.isEmpty ? null : open.first,
      equityAccounts: equity,
      capitalAccountId: idFor(capitalCode),
      incomeSummaryAccountId: idFor(incomeSummaryCode),
      isLoading: false,
    );
    notifyListeners();
    await _loadPreview();
  }

  Future<void> selectYear(FiscalYearModel year) async {
    if (year.isClosed) return;
    _updateState(_state.copyWith(year: year, preview: null));
    await _loadPreview();
  }

  void setCapitalAccount(String id) => _updateState(_state.copyWith(capitalAccountId: id));

  void setIncomeSummaryAccount(String id) => _updateState(_state.copyWith(incomeSummaryAccountId: id));

  /// Statements as at the year end, before closing: what will be closed.
  Future<void> _loadPreview() async {
    final year = _state.year;
    if (year == null) return;
    _updateState(_state.copyWith(isLoading: true));
    final (adjusted, opening) = await (
      _reports.getTrialBalance(companyId: companyId, asOf: year.end, includeClosing: false),
      _reports.getTrialBalance(companyId: companyId, asOf: year.start.subtract(const Duration(days: 1))),
    ).wait;
    if (year != _state.year) return;
    final (a, o) = (adjusted.data, opening.data);
    if (a != null && o != null) {
      _updateState(_state.copyWith(isLoading: false, preview: FinancialStatements(adjusted: a, opening: o)));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(adjusted.isComplete ? opening : adjusted);
    }
  }

  /// Posts the closing entries. On success the year is marked closed here
  /// and [response] holds the net income.
  Future<bool> close() async {
    final year = _state.year;
    final yearId = year?.id;
    final capital = _state.capitalAccountId;
    final summary = _state.incomeSummaryAccountId;
    if (year == null || yearId == null || capital == null || summary == null || _state.isClosing) return false;
    if (capital == summary) {
      notify(MyResponse.error(S.current.errorInvalidClosingAccounts));
      return false;
    }
    _updateState(_state.copyWith(isClosing: true));

    final res = await _reports.closeFiscalYear(
      companyId: companyId,
      fiscalYearId: yearId,
      capitalAccountId: capital,
      incomeSummaryAccountId: summary,
    );

    if (!res.isComplete) {
      _state = _state.copyWith(isClosing: false);
      notify(res);
      return false;
    }
    final closed = FiscalYearModel(
      id: yearId,
      start: year.start,
      end: year.end,
      isClosed: true,
      closedAt: DateTime.now(),
    );
    final years = [for (final y in _state.years) y.id == yearId ? closed : y];
    final nextOpen = years.where((y) => !y.isClosed && y.id != null).firstOrNull;
    _updateState(_state.copyWith(
      isClosing: false,
      years: years,
      year: nextOpen,
      clearYear: nextOpen == null,
      preview: null,
      lastClosed: closed,
    ));
    if (nextOpen != null) await _loadPreview();
    return true;
  }

  /// Today's date, for the post-closing trial balance shortcut.
  DateTime get today => Dates.today();
}
