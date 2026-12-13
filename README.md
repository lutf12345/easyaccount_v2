# eazyAccounting

Burger restaurant management and accounting system (sales, inventory, expenses,
double-entry accounting, reports). Currency: Malaysian Ringgit (RM).

- Plan, schema and roadmap: [docs/PLAN.md](docs/PLAN.md)
- Database notes: [supabase/README.md](supabase/README.md)

## Stack

Flutter 3.41.0 (pinned with fvm) for Android phone/tablet and Windows, with
Supabase (Postgres, Auth, Storage) as the backend.

## Run

```powershell
fvm flutter pub get
fvm flutter test
fvm flutter run -d windows --dart-define-from-file=env.json
```

Copy `env.example.json` to `env.json` and fill in the Supabase URL and anon key.
`env.json` is git-ignored. Building for Windows needs Windows Developer Mode on.
