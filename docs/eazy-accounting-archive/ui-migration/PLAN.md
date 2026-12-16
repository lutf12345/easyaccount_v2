# Plan: make eazy-accounting the same as the sample eazyaccount app (code + database)

**Status:** plan only, nothing executed. Written 16 Dec 2026.
**Supersedes** the earlier "Sample UI clone" plan and `0001-sample-theme-and-shell.patch` in this folder.

| | |
|---|---|
| Target | `C:\Users\HP\Documents\eazy-accounting` (keeps its git history) |
| Source | `C:\Users\HP\Documents\sample\eazyaccount` (read-only; never changed) |
| Method | **Delete and paste.** Back up, remove eazy-accounting's app files, copy the sample's files in, restore the sample's database migrations from its git, build, commit once. |
| Time | About 30 minutes for the files and build, plus about 30 minutes to set up a Supabase project. |

## 1. Why delete and paste is the fastest

- The two apps share almost no code. eazy-accounting uses Riverpod, go_router, feature folders and demo
  in-memory data. The sample uses provider/MVVM, gen-l10n (English + Malay), Supabase services and its own
  schema (`companies`, not `businesses`). Porting screen by screen would mean rewriting everything anyway.
- The sample's code and its schema already fit together. Every `.rpc()` and `.from()` the sample's `lib/`
  calls exists in its 12 migrations (checked 16 Dec).
- eazy-accounting's 8 migrations have **never been run** against a database (see its `supabase/README.md`),
  so replacing the schema loses no data.
- The sample's working folder equals its last commit except for Windows line endings, small edits to
  `analysis_options.yaml`, `pubspec.lock` and generated l10n, and a **deleted `supabase/` folder**.
  The plan copies the working folder (latest) and restores `supabase/` from the sample's git `HEAD`.

## 2. What you get, and what you give up

**After the change, eazy-accounting is the sample app:**
- 5 tabs: Home · Sell · Spend · Stock · More. Reports and Books are under More. Admin approval of
  sign-ups, invite codes, 6 roles, audit log.
- Indigo Material 2 theme, Roboto / RobotoMono / OpenSans, sizes that scale with the screen, English and Malay.
- Platforms: android, windows, plus the sample's ios, macos, linux and web folders.
- Database: the sample's 12 migrations (companies and chart of accounts → receipts permission) and its
  2 SQL test kits (`supabase/tests/admin_access`, `supabase/tests/receipts_permission`).
- Toolchain is unchanged: Flutter 3.41.0 through fvm (both `.fvmrc` files say 3.41.0). The project's
  existing `.fvm/flutter_sdk` is kept.

**Given up from eazy-accounting (kept in the archive branch and backup folder, not deleted for good):**
- Demo mode: built-in sign-in by role with offline data. The sample needs a live Supabase project.
- Approval PINs for voids and refunds, idempotency keys, sen allocation, branches.
- Stock batches and expiry dates, versioned recipes.
- Suppliers, purchase orders and goods receipts. The sample has only "buy stock" and "pay supplier".
- Customers on credit (receivables and ageing).
- Configurable permission switches per role. The sample uses one fixed role matrix.
- Phases 1–5 tests and docs. The docs move to `docs/eazy-accounting-archive/`.
- **Phase 6 (reports) is no longer needed.** Don't start it. Any Phase 6 work already done goes into the archive.

**To go back at any time:** `git switch archive/eazy-accounting-original`, or use the backup folder.

## 3. Decisions (defaults chosen, change before running if you want)

| # | Question | Default in this plan | Alternative |
|---|---|---|---|
| D1 | App identifiers | **Keep the sample's exactly**: Dart package `upsi_accounting`, Android `com.example.upsi_accounting`, Windows `upsi_accounting.exe`, display name "EazyAccounting". Fastest; the copy stays byte-for-byte like the sample. | Rename to `eazy_accounting` / `com.eazyaccounting.eazy_accounting` (step 9, optional). Needed before publishing to Google Play, which rejects `com.example`. |
| D2 | Supabase project | **New project** for eazy-accounting, with the 12 migrations applied in order. | Point eazy-accounting at the sample's existing live project: no database work, but both apps then share users and data. |
| D3 | CI | Keep eazy-accounting's `.github/workflows/ci.yml` (analyze + test) and add the sample's `build-windows.yml`. | Use only the sample's workflow. |
| D4 | Claude settings | Keep eazy-accounting's `.claude/` (graphify skill). The sample's root `CLAUDE.md` comes along too. | Drop either one. |

## 4. Keep / replace map

| Path in eazy-accounting | Action |
|---|---|
| `.git/` | **Keep**: history, plus tag `before-sample-mirror` and branch `archive/eazy-accounting-original` |
| `.fvm/` | **Keep**: local Flutter SDK link (git-ignored) |
| `.claude/` | **Keep** (D4) |
| `.github/` | **Keep** `ci.yml`; the sample's `build-windows.yml` is added (D3) |
| `docs/` | Move the current contents to `docs/eazy-accounting-archive/`; the sample's `docs/` is pasted beside it |
| Everything else (`lib/`, `test/`, `supabase/`, `android/`, `windows/`, `tool/`, `pubspec.*`, `analysis_options.yaml`, `README.md`, `env.example.json`, `.gitignore`, `.metadata`, `.vscode/`, `.fvmrc`, `assets/`, build outputs) | **Delete**, then paste the sample's versions |
| From the sample, **not** copied | `.git/`, `.dart_tool/`, `build/`, `.flutter-plugins-dependencies` (rebuilt by `pub get`) |
| From the sample's git `HEAD` | `supabase/migrations/*.sql` (12 files) and `supabase/tests/**` (9 files) |

## 5. Steps

### Step 1. Before you start
- Close VS Code / Android Studio windows on eazy-accounting, and stop any running `flutter run`.
- Commit or throw away any work in eazy-accounting you care about. The script discards uncommitted
  changes (today that is only the 13 Dec theme edits, which this plan replaces anyway).

### Steps 2–8. Run this script (PowerShell, as your normal user)

```powershell
$ErrorActionPreference = 'Stop'
$docs   = 'C:\Users\HP\Documents'
$app    = "$docs\eazy-accounting"
$sample = "$docs\sample\eazyaccount"
$backup = "$docs\eazy-accounting-backup-$(Get-Date -Format yyyyMMdd-HHmm)"

# 2. Full safety copy (without build caches)
robocopy $app $backup /E /XD build .dart_tool /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Backup failed' }

Set-Location $app
# 3. Drop uncommitted edits, mark the old version
git restore .
git clean -fd -- assets
git tag before-sample-mirror
git branch archive/eazy-accounting-original

# 4. Archive the old docs
New-Item -ItemType Directory docs\eazy-accounting-archive -Force | Out-Null
Get-ChildItem docs -Force | Where-Object Name -ne 'eazy-accounting-archive' |
  Move-Item -Destination docs\eazy-accounting-archive

# 5. Delete the old app files
$keep = '.git', '.fvm', '.claude', '.github', 'docs'
Get-ChildItem -Force | Where-Object { $keep -notcontains $_.Name } | Remove-Item -Recurse -Force

# 6. Paste the sample's working copy
robocopy $sample $app /E /XD .git .dart_tool build .fvm /XF .flutter-plugins-dependencies /NFL /NDL /NJH /NJS | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Copy failed' }

# 7. Restore the sample's database folder from its last commit
$zip = "$env:TEMP\sample-supabase.zip"
git -C $sample archive --format=zip -o $zip HEAD supabase
Expand-Archive $zip -DestinationPath $app -Force
Remove-Item $zip

# 8. Build and test with the pinned SDK
$flutter = "$app\.fvm\flutter_sdk\bin\flutter.bat"
& $flutter pub get
& $flutter gen-l10n
& $flutter analyze lib test
& $flutter test
```

Notes:
- Use the fvm SDK, not the `flutter` on PATH. The sample's `CLAUDE.md` warns that 3.19.6 can't resolve
  `supabase_flutter` and that its `gen-l10n` empties `lib/l10n/gen/`.
- If `analyze` or `test` fails, stop there and compare with the same command run in the sample folder. Copied
  code should behave the same. The usual cause is a stale `pubspec.lock`; run `flutter pub get` again.

### Step 9 (optional, D1). Rename identifiers
Only if you want eazy-accounting's own identity back:
- `pubspec.yaml` `name: eazy_accounting`, then replace `package:upsi_accounting/` with
  `package:eazy_accounting/` in `lib/` and `test/`.
- Android: `namespace` and `applicationId` in `android/app/build.gradle.kts` (the sample also has an old
  `android/app/build.gradle`; keep only the `.kts` one if the build complains). Move
  `MainActivity.kt` to `kotlin/com/eazyaccounting/eazy_accounting/` and fix its `package` line.
- Windows: `project(...)` and `BINARY_NAME` in `windows/CMakeLists.txt`, and the names in `windows/runner/Runner.rc`.
- Re-run step 8.

### Step 10. Set up the database (D2: new Supabase project)
1. Create a Supabase project. Under **Authentication → Sign In / Providers → Email**, turn **off**
   "Confirm email" (admin approval replaces it; see the header of `20261210000000_admin_access.sql`).
2. Apply the 12 migrations **in filename order**, in either of these ways:
   - SQL Editor: paste and run each file, from `20261129000000_…` to `20261211000000_…`.
   - psql: `Get-ChildItem supabase\migrations\*.sql | Sort-Object Name | % { psql "<connection string>" -v ON_ERROR_STOP=1 -1 -f $_.FullName }`
3. The `receipts` storage bucket is created by `20261206000000_expenses.sql`. Check it exists under Storage.
4. Copy `config/supabase.example.json` to `config/supabase.json` (git-ignored) and fill in the project URL
   and **publishable** key only, never the service-role key. VS Code's `launch.json` already passes
   `--dart-define-from-file=config/supabase.json`.
5. Run the app, register your user, then make yourself the first admin in the SQL Editor:
   `update public.profiles set is_admin = true, status = 'active' where email = 'you@example.com';`
6. Optional: the SQL test kits run against a local Postgres with bash + psql:
   `PGHOST=… PGUSER=postgres ./supabase/tests/admin_access/run.sh` (and `receipts_permission/run.sh`).
   Each prints `ALL CHECKS PASSED`.
7. For the GitHub "Build Windows" workflow, add repo secrets `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.

### Step 11. Check and commit
- Walk through `docs/DEMO_GUIDE.md` (copied from the sample): set up a shop, make a sale, record an
  expense, check Home and Reports. Do it on Windows (`flutter run -d windows --dart-define-from-file=config/supabase.json`)
  and on Android.
- Compare side by side with the sample app: same screens, same figures for the same actions.
- Commit once: `git add -A` then `git commit -m "Mirror the sample eazyaccount app and database schema"`.
  `config/supabase.json`, `.fvm/` and `build/` are ignored by the sample's `.gitignore`. Check `git status`
  shows no secrets before committing.

## 6. Done when

- `git log` shows one new commit on `master`. Tag `before-sample-mirror` and branch
  `archive/eazy-accounting-original` point at the old app.
- `flutter analyze lib test` shows the same result as in the sample folder, and `flutter test` passes.
- Apart from the kept folders (`.git`, `.fvm`, `.claude`, `.github/workflows/ci.yml`, `docs/eazy-accounting-archive`),
  the files match the sample: `git diff --no-index --stat` against the sample folder shows only line-ending
  and lockfile noise.
- The new Supabase project has the 12 migrations applied and the `receipts` bucket, and you can sign in as an
  active admin.
- The app runs on Windows and Android against that project.

## 7. Risks

| Risk | Mitigation |
|---|---|
| Something you wanted from eazy-accounting is gone | Backup folder + archive branch + tag. Nothing is lost for good. |
| `Remove-Item` hits a file locked by an IDE or a running app | Close them first (step 1) and re-run the script from step 5. |
| PowerShell `>` would write UTF-16 SQL files | The script restores SQL with `git archive` + `Expand-Archive`, which keeps the bytes as committed. |
| Pointing the app at the sample's live database by mistake | `config/supabase.json` is per-folder and git-ignored. Fill in the new project's values only (D2). |
| `com.example.upsi_accounting` can't be published to Google Play | Step 9 before any store release. |
