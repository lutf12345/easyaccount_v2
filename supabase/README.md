# eazyAccounting database (Supabase)

Everything that touches money or stock lives here as SQL: tables, Row Level
Security, posting functions and their tests. See `docs/PLAN.md` sections 4–6.

## Layout

| Path | Purpose |
|---|---|
| `migrations/` | Numbered SQL migrations, applied in order (`YYYYMMDDHHMMSS_name.sql`) |
| `seed.sql` | Demo business and realistic data for development only (added in Phase 1) |
| `tests/` | pgTAP tests, run with `supabase test db` |
| `functions/` | Edge Functions (the AI assistant in Phase 7) |

## Status

The Phase 1 migrations and tests below were written before any database was
available, so they **have not been run yet**. Expect to fix small errors the
first time `supabase db reset` and `supabase test db` run. Until then the app
runs in demo mode on in-memory data that follows the same rules.

| Migration | Contents |
|---|---|
| `20261213000100_tenancy_and_permissions.sql` | businesses, settings, branches, members, permission catalogue, role grants, invitations, `is_member` / `has_permission`, RLS |
| `20261213000200_ledger_core.sql` | chart of accounts, periods, journal entries and lines, balance and immutability triggers, `post_journal`, `post_manual_journal`, `reverse_journal_entry`, `close_accounting_period`, `account_balances`, `trial_balance`, `dashboard_ledger_summary` |
| `20261213000300_audit_log.sql` | append-only `audit_logs` and triggers on sensitive tables |
| `20261213000400_business_onboarding.sql` | `create_business` (dropped again in 001000), default chart seed (generated from Dart), `invite_member`, `accept_invitation`, `update_member` |
| `20261213000500_products_sales_expenses.sql` | Phase 2: products and categories, `complete_sale`, `void_sale`, `refund_sale`, approval PINs (bcrypt, hidden table, lockout, one-use `request_approval` grants), expense categories, `submit_expense`, `approve_expense`, `reject_expense`, `reverse_expense`, RLS. Not run yet; no pgTAP tests for it yet |
| `20261213000600_inventory.sql` | Phase 3: ingredients, weighted-average stock costing, batches, insert-only movements, versioned recipes, `opening_stock`, `stock_in`, `count_stock`, `record_waste`, `save_recipe`, `recipe_cost`; sale lines deduct their recipe by trigger and post cost of goods sold in the sale entry; voids return stock; `refund_sale` replaced to restock sealed items; `stock_alerts` and `stock_valuation` views; RLS. Not run yet; no pgTAP tests for it yet |
| `20261213000700_accounting.sql` | Phase 4: account kind rules (type, side and code range follow the subtype; no deactivating an account with a balance), `post_opening_balances`, `lock_books_through`, `close_financial_year`, and the statements as report functions: `profit_and_loss`, `balance_sheet`, `equity_changes`, `cash_flow` (direct method), `general_ledger`. Not run yet; no pgTAP tests for it yet |
| `20261213000800_suppliers_and_payables.sql` | Phase 5: suppliers, price history, purchase orders with partial receiving through `stock_in` (owed to the supplier), `record_supplier_invoice` (posts only a price difference), `pay_supplier_invoice`, `supplier_ageing`; customers on credit, `create_customer_invoice` (with SST), `receive_customer_payment`, `customer_ageing`; RLS. Not run yet; no pgTAP tests for it yet |
| `20261213000900_reports.sql` | Phase 6: `sales_report` (by day, week, month, hour, payment, cashier), `product_performance`, `expense_report`, `expense_list_report`, `inventory_valuation`, `stock_movement_report`, `supplier_invoice_report`, `customer_invoice_report`, `payment_report`, `general_journal`, `books_health`. Read-only. Not run yet; no pgTAP tests for it yet |
| `20261213001000_shop_registrations.sql` | Admin module: `platform_admins`, `shop_registrations` (pending, approved, rejected, suspended), `request_shop`, `claim_shop`, `register_shop`, `approve_shop`, `reject_shop`, `suspend_shop`, `restore_shop`; drops `create_business`, so no shop opens without approval; `is_member` and `has_permission` refuse suspended shops. Not run yet |

## The first app admin

The app admin approves new users and registers their shops, and sees no shop's
records. No screen or function can create one. After signing up, run this in
the Supabase SQL editor with the admin's own email:

```sql
insert into public.platform_admins (user_id)
select id from auth.users where email = 'YOUR-EMAIL';
```

Keep **Confirm email** switched on under Authentication. `claim_shop` hands a
registered shop to whoever proves they own that email address, and with
confirmation off anyone could sign up with it.

## Database tests

`tests/001_tenancy_and_ledger.test.sql` covers cross-business isolation,
cashier restrictions, balanced posting, idempotent retries, immutability,
reversals, closed periods and auditing.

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
