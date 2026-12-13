# BurgerBoss database (Supabase)

Everything that touches money or stock lives here as SQL: tables, Row Level
Security, posting functions and their tests. See `docs/PLAN.md` sections 4–6.

## Layout

| Path | Purpose |
|---|---|
| `migrations/` | Numbered SQL migrations, applied in order (`YYYYMMDDHHMMSS_name.sql`) |
| `seed.sql` | Demo business and realistic data for development only (added in Phase 1) |
| `tests/` | pgTAP tests, run with `supabase test db` |
| `functions/` | Edge Functions (the AI assistant in Phase 7) |

## One-time setup on a development machine

The local stack needs the Supabase CLI and Docker Desktop. Neither was
installed when this folder was created.

1. Install Docker Desktop and start it.
2. Install the Supabase CLI, for example with Scoop:

   ```powershell
   scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
   scoop install supabase
   ```

3. From the project root, generate `supabase/config.toml` (this keeps the
   existing `migrations/` and `tests/` folders):

   ```powershell
   supabase init
   ```

4. Start the local stack and apply migrations plus seed:

   ```powershell
   supabase start
   supabase db reset
   ```

5. Put the local `API URL` and `anon key` printed by `supabase start` into
   `env.json`, then run the app:

   ```powershell
   fvm flutter run -d windows --dart-define-from-file=env.json
   ```

## Rules for migrations

- Every business table has `business_id`, RLS enabled, and a policy built on
  `is_member(business_id)` / `has_permission(business_id, ...)`.
- Clients never get `insert`/`update`/`delete` on ledger or stock movement
  tables. Those are written only by posting functions.
- Amounts are `numeric(14,2)`, quantities and unit costs `numeric(14,4)`.
- Never edit a migration that has been applied to a shared database; add a new one.
