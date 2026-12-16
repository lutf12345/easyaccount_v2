import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../base_view_model.dart';

part 'chart_of_accounts_state.dart';

class ChartOfAccountsViewModel extends BaseViewModel {
  /// [companyId] is resolved lazily from `CompanyViewModel`.
  ChartOfAccountsViewModel({
    required String? Function() companyId,
    AccountRepository? repository,
  })  : _companyId = companyId,
        _repository = repository ?? AccountRepository();

  final String? Function() _companyId;
  final AccountRepository _repository;

  ChartOfAccountsState _state = const ChartOfAccountsState();
  ChartOfAccountsState get state => _state;

  void _updateState(ChartOfAccountsState newState) {
    _state = newState;
    notifyListeners();
  }

  /// This VM is app-wide; the page calls this on entry. The template library
  /// is global and kept.
  void reset() {
    consumed();
    _updateState(ChartOfAccountsState(templates: _state.templates));
  }

  /// Loads the account template library once. Failures are silent: the form
  /// still works by typing an account in.
  Future<List<AccountTemplateModel>> loadTemplates() async {
    if (_state.templates.isNotEmpty) return _state.templates;
    final res = await _repository.getTemplates();
    final templates = res.data;
    if (res.isComplete && templates != null) {
      _updateState(_state.copyWith(templates: templates));
      return templates;
    }
    return const [];
  }

  void setQuery(String query) => _updateState(_state.copyWith(query: query));

  void setShowInactive(bool value) => _updateState(_state.copyWith(showInactive: value));

  Future<void> load() async {
    final companyId = _companyId();
    if (_state.isLoading) return;
    if (companyId == null) {
      notify(MyResponse.error(S.current.errorGeneric));
      return;
    }
    _updateState(_state.copyWith(isLoading: true));

    final res = await _repository.getAccounts(companyId: companyId);

    if (res.isComplete) {
      _updateState(_state.copyWith(
        isLoading: false,
        hasLoaded: true,
        accounts: res.data ?? const [],
      ));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(res);
    }
  }

  /// Creates the account, or updates [existing]. Returns the result so the
  /// form can show a failure inline and stay open. Only a 401/403 goes
  /// through [notify], for the page's "session expired" handling.
  Future<MyResponse<AccountModel, dynamic>> save(AccountDraft draft, {AccountModel? existing}) async {
    final companyId = _companyId();
    if (_state.isSaving) return MyResponse.error(S.current.errorGeneric);
    if (existing == null && companyId == null) return MyResponse.error(S.current.errorGeneric);
    _updateState(_state.copyWith(isSaving: true));

    final res = existing == null
        ? await _repository.createAccount(companyId: companyId ?? '', draft: draft)
        : await _repository.updateAccount(id: existing.id, draft: draft);

    _finishSave(res);
    return res;
  }

  /// Hides an account from pickers without losing its history.
  Future<void> setActive(AccountModel account, bool isActive) async {
    if (_state.isSaving) return;
    _updateState(_state.copyWith(isSaving: true));
    final res = await _repository.setActive(account: account, isActive: isActive);
    _finishSave(res, reportErrors: true);
  }

  Future<bool> delete(AccountModel account) async {
    if (_state.isSaving) return false;
    _updateState(_state.copyWith(isSaving: true));

    final res = await _repository.deleteAccount(id: account.id);

    if (res.isComplete) {
      _updateState(_state.copyWith(
        isSaving: false,
        accounts: _state.accounts.where((a) => a.id != account.id).toList(),
      ));
      return true;
    }
    _state = _state.copyWith(isSaving: false);
    notify(res);
    return false;
  }

  /// Puts the saved row in place (or adds it) keeping code order.
  /// Failures go through [notify] when [reportErrors] or when urgent.
  void _finishSave(MyResponse<AccountModel, dynamic> res, {bool reportErrors = false}) {
    final saved = res.data;
    if (res.isComplete && saved != null) {
      final accounts = [
        for (final a in _state.accounts)
          if (a.id != saved.id) a,
        saved,
      ]..sort((a, b) => a.code.compareTo(b.code));
      _updateState(_state.copyWith(isSaving: false, accounts: accounts));
      return;
    }
    _state = _state.copyWith(isSaving: false);
    if (reportErrors || isUrgent(res)) {
      notify(res);
    } else {
      notifyListeners();
    }
  }
}
