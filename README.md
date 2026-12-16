# EazyAccounting

[![CI](https://github.com/lutf12345/easyaccount_v2/actions/workflows/ci.yml/badge.svg)](https://github.com/lutf12345/easyaccount_v2/actions/workflows/ci.yml)

Shop management with real double-entry accounting behind it. Owners record sales and expenses in
plain language; the app posts the journal entries and produces the ledger, trial balance and
financial statements.

Built with Flutter and Supabase, in English and Malay. The Dart package is named `upsi_accounting`.

## Features

**Running the shop**
- **Sell**: product menu, checkout with split payments, voids and refunds, card payouts
- **Spend**: categorised expenses, paid now or later, with receipt photos
- **Owner money**: record money the owner puts in or takes out
- **Stock**: ingredients, recipes, purchases and stock counts. *Currently hidden*; set
  `stockEnabled` in [app_config.dart](lib/app/config/app_config.dart) to bring it back

**Keeping the books**
- Chart of accounts, with a starter chart and account templates
- General journal, with guided entries for common transactions
- Ledger, trial balance, worksheet and year-end closing
- Income statement, financial position, changes in equity and cash flow
- PDF export of reports

**People and access**
- New accounts wait for a system admin's approval
- Staff join a shop with an invite code and are given a role
- Audit log of activity in the shop

| Role | Can do |
|---|---|
| Owner | Everything, including managing members |
| Accountant | Books, sales, expenses, menu, stock, audit log |
| Manager | Same as accountant, without the books |
| Cashier | Sell |
| Inventory staff | Stock |
| Viewer | Read only |

## Getting started

### 1. Prerequisites

- [FVM](https://fvm.app). The project pins Flutter **3.41.0** in [.fvmrc](.fvmrc), and older
  versions cannot resolve the dependencies.
- A [Supabase](https://supabase.com) project
- The platform tools for your target, e.g. Android Studio, or Visual Studio with the
  "Desktop development with C++" workload for Windows

### 2. Install

```sh
git clone https://github.com/lutf12345/easyaccount_v2.git
cd easyaccount_v2
fvm install
fvm flutter pub get
```

### 3. Set up the database

Run every file in [supabase/migrations/](supabase/migrations/) **in filename order**, one at a
time, in the Supabase SQL Editor.

> [!WARNING]
> Use a new Supabase project. The early migrations drop `public.transactions`, and
> `20261204000000_account_classification.sql` deletes all companies and journal entries.

Then, in the Supabase dashboard, turn off **Confirm email** under
*Authentication → Sign In / Providers → Email*. Admin approval replaces it.

### 4. Configure the app

Copy `config/supabase.example.json` to `config/supabase.json` (git-ignored) and fill it in:

| Key | Value |
|---|---|
| `SUPABASE_URL` | Your project URL |
| `SUPABASE_PUBLISHABLE_KEY` | The **publishable** key |
| `SKIP_LOGIN` | `"false"`. Set to `"true"` in development to sign in anonymously; anonymous sign-ins must be enabled in Supabase |

> [!CAUTION]
> Never put the `service_role` or secret key here. These values are compiled into the app.

### 5. Run

```sh
fvm flutter run --dart-define-from-file=config/supabase.json
```

In VS Code, the included launch configurations pass this flag for you.

### 6. Create the first admin

Register in the app; the account will be waiting for approval. Approve it and make it an admin
from the Supabase SQL Editor:

```sql
update public.profiles
set is_admin = true, status = 'active'
where email = 'you@example.com';
```

Sign in again. From then on, this admin can approve other accounts inside the app.

## Development

| Task | Command |
|---|---|
| Analyze | `fvm flutter analyze lib test` |
| Test | `fvm flutter test` |
| Regenerate strings | `fvm flutter gen-l10n` |

CI runs the analyzer and tests on every pull request and every push to `main`.

**Strings.** Add each one to both `app_en.arb` and `app_ms.arb` in [lib/l10n/arb/](lib/l10n/arb/),
then regenerate.

**Database tests.** The scripts in [supabase/tests/](supabase/tests/) check access rules against a
throwaway local Postgres. They need Bash and `psql`, and are not part of CI:

```sh
PGHOST=/tmp PGPORT=5432 PGUSER=postgres ./supabase/tests/admin_access/run.sh
PGHOST=/tmp PGPORT=5432 PGUSER=postgres ./supabase/tests/receipts_permission/run.sh
```

## Architecture

MVVM with `provider`. Each layer talks only to the one below it:

```
View  →  ViewModel  →  Repository  →  Services  →  Supabase
```

```
lib/
  app/
    config/       start-up and build-time switches
    model/        data models
    service/      Supabase calls, the only layer that touches the backend
    repository/   turns raw rows into models
    viewmodel/    screen state and actions
    view/         pages and widgets
    utils/        money, dates, PDF and layout helpers
  l10n/           English and Malay strings
supabase/
  migrations/     schema, security policies and database functions
  tests/          access-rule checks
```

Read [docs/viewmodel_provider_pattern.md](docs/viewmodel_provider_pattern.md) before adding a
feature. The dashboard is the reference implementation.

The accounting rules live in the database, not the app:

- An entry posts only if its debits equal its credits and its fiscal year is open.
- Posted entries cannot be edited or deleted; mistakes are corrected with a reversing entry.
- Row-level security keeps each shop's data to its own members.

## Building for Windows

Run the **Build Windows** workflow from the repository's Actions tab. It needs the repository
secrets `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`, and uploads `EazyAccounting-windows`, which
is kept for 7 days.

To build locally on Windows:

```sh
fvm flutter build windows --release --dart-define-from-file=config/supabase.json
```

The output is in `build/windows/x64/runner/Release/`. Distribute the whole folder, not just the
`.exe`.
