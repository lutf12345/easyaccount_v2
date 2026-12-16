import '../../model/report/report_models.dart';
import '../../repository/report_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'trial_balance_state.dart';

/// Trial balance as at a date. Owned by the page.
class TrialBalanceViewModel extends BaseViewModel {
  TrialBalanceViewModel({
    required this.companyId,
    DateTime? asOf,
    TrialBalanceMode mode = TrialBalanceMode.adjusted,
    ReportRepository? repository,
  }) : _repository = repository ?? ReportRepository() {
    _state = TrialBalanceState(asOf: Dates.dateOnly(asOf ?? DateTime.now()), mode: mode);
  }

  final String companyId;
  final ReportRepository _repository;

  late TrialBalanceState _state;
  TrialBalanceState get state => _state;

  void _updateState(TrialBalanceState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> setAsOf(DateTime date) async {
    _updateState(_state.copyWith(asOf: Dates.dateOnly(date)));
    await load();
  }

  Future<void> setMode(TrialBalanceMode mode) async {
    if (mode == _state.mode) return;
    _updateState(_state.copyWith(mode: mode));
    await load();
  }

  void setHideZero(bool value) => _updateState(_state.copyWith(hideZero: value));

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final (asOf, mode) = (_state.asOf, _state.mode);

    final res = await _repository.getTrialBalance(
      companyId: companyId,
      asOf: asOf,
      includeAdjusting: mode.includeAdjusting,
      includeClosing: mode.includeClosing,
    );
    if (asOf != _state.asOf || mode != _state.mode) return; // superseded

    if (res.isComplete) {
      _updateState(_state.copyWith(isLoading: false, model: res.data));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(res);
    }
  }
}
