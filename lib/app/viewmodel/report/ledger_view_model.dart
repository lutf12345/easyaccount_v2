import '../../model/account/account_model.dart';
import '../../model/report/report_models.dart';
import '../../repository/account_repository.dart';
import '../../repository/report_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'ledger_state.dart';

/// One account's general ledger for a date range. Owned by the page.
class LedgerViewModel extends BaseViewModel {
  /// The range defaults to the current fiscal year up to today.
  LedgerViewModel({
    required this.companyId,
    required int fiscalYearStartMonth,
    String? accountId,
    DateTime? from,
    DateTime? to,
    DateTime? today,
    AccountRepository? accountRepository,
    ReportRepository? reportRepository,
  })  : _accounts = accountRepository ?? AccountRepository(),
        _reports = reportRepository ?? ReportRepository() {
    final end = Dates.dateOnly(to ?? today ?? DateTime.now());
    _state = LedgerState(
      accountId: accountId,
      from: Dates.dateOnly(from ?? Dates.fiscalYearStart(end, fiscalYearStartMonth)),
      to: end,
    );
  }

  final String companyId;
  final AccountRepository _accounts;
  final ReportRepository _reports;

  late LedgerState _state;
  LedgerState get state => _state;

  void _updateState(LedgerState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Accounts for the picker, then the ledger if an account is preselected.
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final res = await _accounts.getAccounts(companyId: companyId);
    if (!res.isComplete) {
      _state = _state.copyWith(isLoading: false);
      notify(res);
      return;
    }
    _state = _state.copyWith(accounts: res.data ?? const [], isLoading: false);
    if (_state.accountId != null) {
      await _load();
    } else {
      notifyListeners();
    }
  }

  Future<void> selectAccount(String accountId) async {
    if (accountId == _state.accountId) return;
    _updateState(_state.copyWith(accountId: accountId, ledger: null));
    await _load();
  }

  /// [from] after [to] is swapped rather than rejected.
  Future<void> setRange(DateTime from, DateTime to) async {
    final a = Dates.dateOnly(from), b = Dates.dateOnly(to);
    _updateState(_state.copyWith(from: a.isAfter(b) ? b : a, to: a.isAfter(b) ? a : b));
    await _load();
  }

  Future<void> refresh() => _load();

  void setTAccount(bool value) => _updateState(_state.copyWith(tAccount: value));

  Future<void> _load() async {
    final accountId = _state.accountId;
    if (accountId == null) return;
    _updateState(_state.copyWith(isLoading: true));

    final (from, to) = (_state.from, _state.to);
    final res = await _reports.getLedger(accountId: accountId, from: from, to: to);
    // A newer request replaced this one.
    if (accountId != _state.accountId || from != _state.from || to != _state.to) return;

    if (res.isComplete) {
      _updateState(_state.copyWith(isLoading: false, ledger: res.data));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(res);
    }
  }
}
