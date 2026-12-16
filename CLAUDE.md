# upsi_accounting

Flutter app (Supabase backend, `provider` state management, gen-l10n en/ms).

## Toolchain

Use the fvm-pinned SDK: `.fvm/flutter_sdk/bin/flutter` (3.41.0). The `flutter` on PATH is 3.19.6
and cannot resolve `supabase_flutter`; its `gen-l10n` also empties `lib/l10n/gen/`.

- Analyze: `.fvm/flutter_sdk/bin/flutter analyze lib test`
- Test: `.fvm/flutter_sdk/bin/flutter test`
- Regenerate strings: `.fvm/flutter_sdk/bin/flutter gen-l10n`
- Run: `.fvm/flutter_sdk/bin/flutter run --dart-define-from-file=config/supabase.json`
  (git-ignored; copy `config/supabase.example.json`). VS Code's launch.json passes the same flag.
  Only the publishable key belongs there — never the service_role/secret key.
- Database: migrations in `supabase/migrations/`, applied in filename order.

## Architecture

Follow [docs/viewmodel_provider_pattern.md](docs/viewmodel_provider_pattern.md) for every feature:
View → ViewModel (`BaseViewModel`) → Repository → Services (`BaseServices`, the only Supabase layer),
results wrapped in `MyResponse`. The dashboard feature is the reference implementation.
