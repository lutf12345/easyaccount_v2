import '../../model/company/company_model.dart';
import '../../repository/company_repository.dart';
import '../base_view_model.dart';

part 'company_state.dart';

/// The signed-in user's company and role. Other VMs read the company id
/// through an injected callback (see `providerAssets()`).
class CompanyViewModel extends BaseViewModel {
  CompanyViewModel({CompanyRepository? repository})
      : _repository = repository ?? CompanyRepository();

  final CompanyRepository _repository;

  CompanyState _state = const CompanyState();
  CompanyState get state => _state;

  void _updateState(CompanyState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Called when a user signs in, so no data from a previous user remains.
  void reset() {
    consumed();
    _updateState(const CompanyState());
  }

  Future<void> load() async {
    if (_state.isLoading) return;
    _updateState(_state.copyWith(isLoading: true, loadFailed: false));

    final res = await _repository.getMyMembership();

    if (res.isComplete) {
      _updateState(_state.copyWith(isLoading: false, hasLoaded: true, membership: res.data));
    } else {
      _state = _state.copyWith(isLoading: false, hasLoaded: false, loadFailed: true);
      notify(res);
    }
  }

  /// Joins someone's shop with their invite code, then loads it.
  Future<void> join(String code) async {
    if (_state.isSaving) return;
    _updateState(_state.copyWith(isSaving: true));
    final res = await _repository.acceptInvite(code);
    _state = _state.copyWith(isSaving: false);
    if (res.isComplete) {
      await load();
    } else {
      notify(res);
    }
  }

  Future<void> create({
    required String name,
    String? registrationNo,
    required int fiscalYearStartMonth,
  }) async {
    if (_state.isSaving) return;
    _updateState(_state.copyWith(isSaving: true));

    final res = await _repository.createCompany(
      name: name,
      registrationNo: registrationNo,
      fiscalYearStartMonth: fiscalYearStartMonth,
    );

    if (res.isComplete) {
      _state = _state.copyWith(isSaving: false);
      await load(); // fetch the company row and role the RPC created
    } else {
      _state = _state.copyWith(isSaving: false);
      notify(res);
    }
  }
}
