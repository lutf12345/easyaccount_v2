import '../../model/admin/admin_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/admin_repository.dart';
import '../base_view_model.dart';

/// The admin's Users page: every account, filtered by status and search.
/// Owned by the page.
class UsersViewModel extends BaseViewModel {
  UsersViewModel({required this.myUserId, AdminRepository? repository}) : _repository = repository ?? AdminRepository();

  /// The admin's own id: their row gets no actions.
  final String? myUserId;
  final AdminRepository _repository;

  List<AppUserModel> users = const [];
  AccountStatus filter = AccountStatus.pending;
  String query = '';
  bool isLoading = false;
  bool isSaving = false;

  /// [users] in the current tab, matching the search.
  List<AppUserModel> get visible => [
        for (final u in users)
          if (u.status == filter && u.matches(query)) u,
      ];

  int countOf(AccountStatus status) => users.where((u) => u.status == status).length;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    final res = await _repository.getUsers();
    isLoading = false;
    if (res.isComplete) {
      users = res.data ?? const [];
      notifyListeners();
    } else {
      notify(res);
    }
  }

  void setFilter(AccountStatus value) {
    if (value == filter) return;
    filter = value;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  Future<MyResponse<void, dynamic>> approve(AppUserModel user) =>
      _act(() => _repository.setStatus(userId: user.userId, status: AccountStatus.active));

  Future<MyResponse<void, dynamic>> enable(AppUserModel user) =>
      _act(() => _repository.setStatus(userId: user.userId, status: AccountStatus.active));

  Future<MyResponse<void, dynamic>> disable(AppUserModel user, {String? reason}) =>
      _act(() => _repository.setStatus(userId: user.userId, status: AccountStatus.disabled, reason: reason));

  Future<MyResponse<void, dynamic>> setAdmin(AppUserModel user, bool value) =>
      _act(() => _repository.setAdmin(userId: user.userId, value: value));

  Future<MyResponse<void, dynamic>> _act(Future<MyResponse<void, dynamic>> Function() action) async {
    isSaving = true;
    notifyListeners();
    final res = await action();
    isSaving = false;
    if (res.isComplete) {
      await load();
    } else {
      notify(res);
    }
    return res;
  }
}
