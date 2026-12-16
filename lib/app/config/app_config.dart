/// Build-time switches, set in `config/supabase.json` and passed with
/// `--dart-define-from-file`.
abstract final class AppConfig {
  /// Development only: skip the login page and sign in as an anonymous
  /// Supabase user. Needs "Allow anonymous sign-ins" enabled in Supabase
  /// (Authentication → Sign In / Providers). Leave off for real users:
  /// an anonymous account is lost when the app's data is cleared.
  static const bool skipLogin = bool.fromEnvironment('SKIP_LOGIN');

  /// Stock (inventory) module. Temporarily disabled for all users until
  /// further notice: hides the Stock tab and the dashboard's stock shortcuts.
  /// Set back to true to bring it back.
  static const bool stockEnabled = false;
}
