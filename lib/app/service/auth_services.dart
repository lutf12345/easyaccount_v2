import 'package:supabase_flutter/supabase_flutter.dart';

import '../model/network/my_response.dart';
import 'base_services.dart';

class AuthServices extends BaseServices {
  AuthServices({super.client});

  Future<MyResponse<dynamic, dynamic>> signIn({
    required String email,
    required String password,
  }) =>
      callAPI((client) => client.auth.signInWithPassword(email: email, password: password));

  /// `data` is stored as the user's metadata (e.g. `full_name`).
  Future<MyResponse<dynamic, dynamic>> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? data,
  }) =>
      callAPI((client) => client.auth.signUp(email: email, password: password, data: data));

  /// Creates a session for a new anonymous user (dev "skip login" mode).
  Future<MyResponse<dynamic, dynamic>> signInAnonymously() =>
      callAPI((client) => client.auth.signInAnonymously());

  Future<MyResponse<dynamic, dynamic>> signOut() =>
      callAPI((client) => client.auth.signOut());

  /// The current user, or null when signed out or Supabase isn't initialized.
  User? get currentUser {
    try {
      return client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Emits on sign-in, sign-out and token refresh. Empty when Supabase isn't
  /// initialized (no dart-defines), so the app shows the login page.
  Stream<AuthState> authStateChanges() {
    try {
      return client.auth.onAuthStateChange;
    } catch (_) {
      return const Stream.empty();
    }
  }
}
