import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/network/my_response.dart';
import '../service/auth_services.dart';

/// Outcome of a successful sign-up.
enum SignUpResult {
  /// A session was created: the auth listener moves the app on.
  signedIn,

  /// The project requires email confirmation before the first login.
  confirmEmail,
}

class AuthRepository {
  AuthRepository({AuthServices? services}) : _services = services ?? AuthServices();

  final AuthServices _services;

  bool get isSignedIn => _services.currentUser != null;

  String? get email => _services.currentUser?.email;

  String? get fullName {
    final name = _services.currentUser?.userMetadata?['full_name'];
    return name is String && name.isNotEmpty ? name : null;
  }

  /// `true` while a session exists, `false` after sign-out.
  Stream<bool> signedInChanges() =>
      _services.authStateChanges().map((state) => state.session != null);

  Future<MyResponse<void, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    final res = await _services.signIn(email: email.trim(), password: password);
    if (res.status != ResponseStatus.COMPLETE) return MyResponse.error(_mapAuthError(res.error));
    return MyResponse.complete(null);
  }

  Future<MyResponse<SignUpResult, dynamic>> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final res = await _services.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );
    if (res.status != ResponseStatus.COMPLETE) return MyResponse.error(_mapAuthError(res.error));
    final data = res.data;
    if (data is! AuthResponse) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.session != null ? SignUpResult.signedIn : SignUpResult.confirmEmail,
    );
  }

  Future<MyResponse<void, dynamic>> signInAnonymously() async {
    final res = await _services.signInAnonymously();
    if (res.status != ResponseStatus.COMPLETE) return MyResponse.error(_mapAuthError(res.error));
    return MyResponse.complete(null);
  }

  Future<MyResponse<void, dynamic>> signOut() async {
    final res = await _services.signOut();
    if (res.status != ResponseStatus.COMPLETE) return MyResponse.error(res.error);
    return MyResponse.complete(null);
  }

  /// Login/sign-up failures are never "session expired", so known ones become
  /// localized strings. Anything else keeps the original exception.
  Object? _mapAuthError(Object? error) {
    if (error is! AuthException) return error;
    return switch (error.code) {
      'invalid_credentials' => S.current.errorInvalidCredentials,
      'email_not_confirmed' => S.current.errorEmailNotConfirmed,
      'user_already_exists' || 'email_exists' => S.current.errorEmailTaken,
      'weak_password' => S.current.errorWeakPassword,
      'over_request_rate_limit' || 'over_email_send_rate_limit' => S.current.errorTooManyAttempts,
      'anonymous_provider_disabled' => S.current.errorAnonymousDisabled,
      _ => error,
    };
  }
}
