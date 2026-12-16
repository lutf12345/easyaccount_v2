import '../../model/admin/admin_models.dart';
import '../../repository/admin_repository.dart';
import '../base_view_model.dart';

/// The signed-in user's account status: decides whether `AccountGate` shows
/// the app, "waiting for approval" or "account disabled".
///
/// For an admin it also holds the choice made on the admin menu: approve
/// users, or enter the normal dashboard.
///
/// App-wide (see `providerAssets()`); reset on sign-out.
class AccountViewModel extends BaseViewModel {
  AccountViewModel({AdminRepository? repository}) : _repository = repository ?? AdminRepository();

  final AdminRepository _repository;

  /// Shared with the Users page, so both talk to the same backend.
  AdminRepository get repository => _repository;

  AccountModel? _account;
  AccountModel? get account => _account;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _loadFailed = false;
  bool get loadFailed => _loadFailed;

  AccountStatus? get status => _account?.status;
  bool get isAdmin => _account?.isAdmin ?? false;

  /// Admins only: false shows the admin menu, true the normal app.
  bool _inDashboard = false;
  bool get inDashboard => _inDashboard;

  /// Sign-ups waiting for approval, shown on the admin menu. Null until loaded.
  int? _pendingCount;
  int? get pendingCount => _pendingCount;

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _loadFailed = false;
    notifyListeners();
    final res = await _repository.getMyAccount();
    _isLoading = false;
    if (res.isComplete) {
      _account = res.data;
      notifyListeners();
      if (isAdmin) await loadPendingCount();
    } else {
      _loadFailed = true;
      notify(res);
    }
  }

  /// Best effort: a failure just leaves the count off the menu.
  Future<void> loadPendingCount() async {
    if (!isAdmin) return;
    final res = await _repository.getUsers();
    if (!res.isComplete) return;
    _pendingCount = (res.data ?? const []).where((u) => u.status == AccountStatus.pending).length;
    notifyListeners();
  }

  void enterDashboard() {
    if (_inDashboard) return;
    _inDashboard = true;
    notifyListeners();
  }

  void backToAdminMenu() {
    if (!_inDashboard) return;
    _inDashboard = false;
    notifyListeners();
    loadPendingCount();
  }

  void reset() {
    _account = null;
    _isLoading = false;
    _loadFailed = false;
    _inDashboard = false;
    _pendingCount = null;
    consumed();
    notifyListeners();
  }
}
