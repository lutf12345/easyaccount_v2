/// Build-time configuration, passed in with
/// `fvm flutter run --dart-define-from-file=env.json`.
///
/// `env.json` is git-ignored. Copy `env.example.json` to `env.json`
/// and fill in your Supabase project values.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
