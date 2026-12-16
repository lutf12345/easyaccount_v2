import 'dart:async';

import '../../config/app_config.dart';
import '../../repository/auth_repository.dart';
import '../base_view_model.dart';

/// Simple VM: a few fields, so no separate State class.
///
/// Owns the signed-in flag that `AuthGate` switches on. Other VMs that need
/// to log out get a `logout` callback injected in `providerAssets()`
/// instead of importing this VM.
class AuthViewModel extends BaseViewModel {
  /// [onSignedOut] clears other VMs' data, so the next user starts clean.
  /// [skipLogin] defaults to the `SKIP_LOGIN` build switch.
  AuthViewModel({AuthRepository? repository, void Function()? onSignedOut, bool? skipLogin})
      : _repository = repository ?? AuthRepository(),
        _onSignedOut = onSignedOut,
        skipLogin = skipLogin ?? AppConfig.skipLogin;

  /// Dev mode: no login page; sign in anonymously instead.
  final bool skipLogin;

  final AuthRepository _repository;
  final void Function()? _onSignedOut;
  StreamSubscription<bool>? _subscription;

  bool _isSignedIn = false;
  bool get isSignedIn => _isSignedIn;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  bool _isLoggingOut = false;
  bool get isLoggingOut => _isLoggingOut;

  String? get email => _repository.email;
  String? get fullName => _repository.fullName;

  /// Reads the stored session and follows later changes. Safe to call from
  /// `initState`: it doesn't notify synchronously.
  void start() {
    if (_subscription != null) return;
    _isSignedIn = _repository.isSignedIn;
    _subscription = _repository.signedInChanges().listen(_setSignedIn);
    if (skipLogin && !_isSignedIn) {
      // Not awaited, and notifies only after the first await.
      signInAnonymously();
    }
  }

  /// Dev "skip login": a new anonymous Supabase user. Reused on later
  /// launches, since Supabase keeps the session on the device.
  Future<void> signInAnonymously() async {
    if (_isSubmitting) return;
    _isSubmitting = true;
    final res = await _repository.signInAnonymously();
    _isSubmitting = false;
    if (res.isComplete) _isSignedIn = true;
    notify(res);
  }

  Future<void> login({required String email, required String password}) async {
    if (_isSubmitting) return;
    _setSubmitting(true);
    final res = await _repository.signIn(email: email, password: password);
    _isSubmitting = false; // notify() below rebuilds once
    if (res.isComplete) _isSignedIn = true; // don't wait for the stream
    notify(res);
  }

  /// On success [response] holds a [SignUpResult].
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    if (_isSubmitting) return;
    _setSubmitting(true);
    final res = await _repository.signUp(fullName: fullName, email: email, password: password);
    _isSubmitting = false;
    if (res.data == SignUpResult.signedIn) _isSignedIn = true;
    notify(res);
  }

  /// Clears the local session. A failure is ignored on purpose: this runs
  /// after a session expired, when the server call is expected to fail.
  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    notifyListeners();
    await _repository.signOut();
    _isLoggingOut = false;
    _setSignedIn(false);
    notifyListeners();
  }

  void _setSignedIn(bool value) {
    if (value == _isSignedIn) return;
    _isSignedIn = value;
    if (!value) _onSignedOut?.call();
    notifyListeners();
  }

  void _setSubmitting(bool value) {
    _isSubmitting = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
