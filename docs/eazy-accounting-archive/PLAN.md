# eazyAccounting: Development Plan

Status: draft for review, 13 Dec 2026. No code has been written against this plan yet.

This plan turns the eazyAccounting PRD into an incremental build for the existing project. It covers what exists today, the architecture, the database schema, the chart of accounts, how sales, inventory and accounting post together, the phased roadmap, and the testing strategy. Open questions for the owner are collected in section 12.

---

## 1. What exists today

Inspected `C:\Users\HP\Documents\eazy-accounting`:

| Item | Current state |
|---|---|
| Framework | Flutter 3.41.0, pinned with fvm (`.fvmrc`), Dart SDK `^3.11.0` |
| Package name | `eazy_accounting` (app title "Eazy Accounting") |
| Platforms | `android/` and `windows/` only. No `web/`, `ios/`, `macos/` |
| Dependencies | `supabase_flutter ^2.18.5`, `cupertino_icons`, `flutter_lints` |
| Config | `lib/config/env.dart` reads `SUPABASE_URL` / `SUPABASE_ANON_KEY` via `--dart-define-from-file=env.json`; `env.json` is gitignored, `env.example.json` is the template |
| Code | `lib/main.dart` initialises Supabase and shows a placeholder home page |
| Tests | Default `test/widget_test.dart` |
| Backend | No `supabase/` folder yet: no migrations, functions, or seed |
| Git | Repo on `master`, nothing committed yet |

So this is a clean scaffold. The PRD says to follow the existing stack, so eazyAccounting is planned as **Flutter + Supabase**, not the PRD's suggested Next.js stack. The PRD's ideas map across directly:

| PRD suggestion | eazyAccounting equivalent |
|---|---|
| Next.js + TypeScript | Flutter (Dart), one codebase for Android phone/tablet, Windows, and optionally web |
| Tailwind + component library | Material 3 theme with eazyAccounting tokens and a shared widget library in `lib/core/ui/` |
| Server functions / API | Postgres functions (RPC) for all writes that touch money or stock; Supabase Edge Functions for AI and anything needing secrets |
| PostgreSQL + Prisma/Drizzle | Supabase Postgres, schema managed by SQL migrations (Supabase CLI) |
| Session auth | Supabase Auth (bcrypt password hashing, JWT sessions with refresh) |
| Recharts | `fl_chart` |
| Zod | Dart form validators on the client, plus `CHECK` constraints and validation inside RPCs on the server (the server is the source of truth) |

**Platform note to confirm:** the PRD says "responsive web application", while the project targets Android and Windows. Flutter can also build for web from the same code, so adding web later is cheap (`flutter create --platforms web .`). The plan designs every screen responsively (phone, tablet, desktop breakpoints) regardless, so the choice only affects build targets. See Q1 in section 12.

---

## 2. Architecture

### 2.1 Principles

1. **The database enforces the money rules.** Every operation that creates a journal entry or moves stock runs inside one Postgres function, in one transaction. The Flutter app never inserts into `journal_entries`, `journal_entry_lines` or `inventory_movements` directly. Row Level Security (RLS) denies those inserts to clients.
2. **Business isolation by `business_id`.** Every business table carries `business_id`, and every RLS policy checks that the caller is an active member of that business.
3. **Permissions are checked on the server.** The app hides buttons a role cannot use, but RLS and checks inside each RPC are what actually block the action.
4. **Posted records are immutable.** Posted journal entries, completed sales and stock movements cannot be updated or deleted (enforced by triggers). Corrections are reversal entries.
5. **Retries are safe.** Every posting RPC takes a client-generated `idempotency_key` (UUID). A retried call returns the original result instead of posting twice.
6. **UI is separate from logic.** Pure calculations (cart totals, tax, margins) live in a plain Dart `domain` layer with unit tests, and the same rules are re-applied on the server, which computes the final stored figures.
7. **Money is never a `double`.** Postgres uses `numeric(14,2)` for amounts, `numeric(14,4)` for quantities and unit costs. Dart uses the `decimal` package, and JSON carries amounts as strings.

### 2.2 System view

```
Flutter app (Android / Windows / optional web)
  ├─ presentation: screens, responsive shell, shared widgets
  ├─ application: Riverpod controllers / state
  ├─ domain: entities, pure calculations, validators
  └─ data: repositories → supabase_flutter
                │
                ▼
Supabase
  ├─ Auth: email+password, JWT sessions
  ├─ Postgres
  │    ├─ tables with RLS (business_id isolation, role permissions)
  │    ├─ RPC posting functions (sales, refunds, expenses, stock, POs, payroll, journals)
  │    ├─ reporting functions and views (dashboard, P&L, TB, BS, cash flow)
  │    └─ triggers: audit log, immutability, journal balance check
  ├─ Storage: receipts, product images (private buckets, per-business paths)
  ├─ Edge Functions: AI assistant (Claude API), optional scheduled alerts
  └─ pg_cron (optional): daily low-stock / expiry alert generation
```

### 2.3 Flutter packages (proposed)

| Need | Package |
|---|---|
| State management | `flutter_riverpod` (+ `riverpod_annotation` / codegen) |
| Routing with role guards | `go_router` |
| Models | `freezed` + `json_serializable` |
| Money / quantities | `decimal` |
| Dates and RM formatting | `intl` (locale `ms_MY` / `en_MY`, timezone Asia/Kuala_Lumpur) |
| Charts | `fl_chart` |
| PDF export and print | `pdf` + `printing` |
| CSV export | `csv` + `file_saver` (or `share_plus` on Android) |
| Images and receipts | `image_picker`, `file_picker` |
| UUIDs for idempotency keys | `uuid` |
| Tests | `flutter_test`, `mocktail`, `integration_test` |

Versions are pinned when each package is added, after checking pub.dev for the current release.

### 2.4 Code layout

Feature-first, each feature split into the four layers above:

```
lib/
  main.dart
  app/                 # MaterialApp, router, theme, responsive shell
  config/env.dart      # (exists)
  core/
    ui/                # shared widgets: AppCard, StatTile, DataTableX, MoneyField,
                       # EmptyState, ErrorState, LoadingState, ConfirmDialog
    money/             # Money type over Decimal, RM formatting, rounding rules
    auth/              # session, current business, current role/permissions
    errors/            # typed failures mapped from Postgres error codes
  features/
    auth/  dashboard/  sales/  pos/  products/  inventory/  recipes/
    expenses/  accounting/  employees/  suppliers/  reports/  settings/  assistant/
      each: data/ domain/ application/ presentation/
supabase/
  config.toml
  migrations/          # numbered SQL migrations
  seed.sql             # demo business with realistic data (dev only)
  functions/assistant/ # Edge Function
  tests/               # pgTAP tests
docs/
  PLAN.md
```

### 2.5 UI shell

- Theme tokens from the PRD: primary `#171717`, secondary `#F97316`, background `#F8FAFC`, cards `#FFFFFF`, plus success/warning/error.
- Breakpoints: under 600 px uses bottom navigation (5 items + "More"); 600 to 1024 px uses a collapsible navigation rail; over 1024 px uses a full left sidebar and top bar.
- Navigation items are filtered by the user's permissions (a cashier sees POS, My Sales, Daily Summary).
- Every list and form screen ships with loading, empty, error and success states from `core/ui`.
- POS is designed touch-first for a tablet in landscape: large product tiles by category, cart panel, numeric keypad for cash tendered.

---

## 3. Roles and permissions

Roles live per business in `business_members.role` (`owner`, `manager`, `cashier`). Fine-grained permissions sit on top so the owner can configure what managers see.

- `permissions`: fixed catalogue, e.g. `sales.create`, `sales.void`, `sales.refund`, `sales.view_all`, `expenses.create`, `expenses.approve`, `inventory.adjust`, `accounting.view`, `accounting.post_manual`, `reports.financial`, `reports.operational`, `suppliers.manage`, `settings.manage`, `users.manage`.
- `role_permissions (business_id, role, permission)`: seeded with defaults when a business is created; the owner can toggle manager permissions in Settings. Owner always has everything.
- SQL helpers used by RLS and RPCs: `is_member(business_id)`, `has_permission(business_id, perm)`, `current_role_in(business_id)`.

Default matrix:

| Area | Owner | Manager | Cashier |
|---|---|---|---|
| POS / create sale | ✓ | ✓ | ✓ |
| View sales | all | all | own only |
| Void / refund | ✓ | ✓ (configurable) | needs manager PIN or approval |
| Products, recipes | ✓ | ✓ | view only |
| Inventory movements | ✓ | ✓ | none |
| Expenses | ✓ create/approve | create; approve if granted | none |
| Accounting, financial reports | ✓ | if granted | none |
| Suppliers, POs | ✓ | ✓ | none |
| Settings, users | ✓ | none | none |

**Void and refund authorisation:** a cashier can request a void; it needs a manager or owner to approve, either signed in or by entering a manager PIN (stored as a bcrypt hash in `approval_pins`, which no client can read; five wrong PINs lock PIN approval for 15 minutes; a correct PIN yields a one-use, two-minute approval). The approver is recorded on the refund/void row and in the audit log.

---

## 4. Database schema

All tables: `id uuid primary key default gen_random_uuid()`, `business_id uuid not null references businesses`, `created_at timestamptz default now()`, `updated_at timestamptz` (trigger-maintained), `created_by uuid references auth.users`. Soft-deletable master data uses `deleted_at timestamptz`. Indexes on `(business_id, <date column>)` and on every foreign key.

Dates: timestamps are stored as `timestamptz` (UTC). Each business has a `timezone` setting (default `Asia/Kuala_Lumpur`), and "business date" for reports is derived from it.

### 4.1 Tenancy and auth
- `profiles` (id = `auth.users.id`, full_name, phone)
- `platform_admins` (user_id): runs the app itself. Approves new users and registers their shops; gets no access to any shop's records.
- `shop_registrations` (user_id, email, owner_name, phone, shop_name, registration_no, address, status `pending` | `approved` | `rejected` | `suspended`, reason, business_id): approval creates the shop and makes the applicant its owner. `suspended_shops` blocks every member of a suspended shop.
- `businesses` (name, registration_no, address, currency `MYR`, timezone, sst_registration_no)
- `business_settings` (business_id PK, tax config, rounding, refund stock policy, default accounts per payment method, low-stock defaults, financial year start)
- `branches` (name, address, is_default). MVP uses one default branch; columns exist so multi-branch needs no migration later.
- `business_members` (business_id, user_id, role, status), unique (business_id, user_id); approval PIN hashes live in `approval_pins`
- `permissions`, `role_permissions`
- `invitations` (email, role, token_hash, expires_at): the owner invites managers and cashiers.

### 4.2 Products and recipes
- `product_categories` (name, sort_order, `revenue_account_id` → e.g. Food Sales or Beverage Sales)
- `products` (category_id, name, sku unique per business, description, selling_price, `cost_price_mode` = `recipe` | `manual`, manual_cost_price, image_path, is_available, track_inventory, deleted_at)
- `product_modifiers` (optional add-ons such as extra cheese, with price and their own recipe lines)
- `product_recipes` (product_id, version, is_active, effective_from): versioned so old sales keep the recipe they used
- `recipe_items` (recipe_id, ingredient_id, quantity in ingredient base unit, waste_factor)

Delete rule: a product with sales history can only be deactivated (`is_available = false`) or soft-deleted, never hard-deleted (FK `on delete restrict` from `sale_items`).

### 4.3 Inventory
- `units` (code, name, dimension: `count` | `mass` | `volume`, factor to base: g, ml, pcs)
- `ingredients` (name, base_unit, purchase_unit + conversion factor, min_stock, reorder_qty, track_expiry, **`qty_on_hand`**, **`avg_unit_cost`**, inventory_account_id). The two bold columns are maintained only by posting functions.
- `stock_batches` (ingredient_id, branch_id, qty_received, qty_remaining, unit_cost, expiry_date): for expiry tracking
- `inventory_movements` (ingredient_id, branch_id, batch_id, type: `stock_in` | `sale_consumption` | `refund_return` | `adjustment` | `waste` | `transfer_out` | `transfer_in` | `opening`, qty (signed, base unit), unit_cost, total_cost, source_type + source_id, journal_entry_id, reason, idempotency_key). Insert-only.
- `stock_adjustments` (header for a stock count or adjustment: reason, approved_by, journal_entry_id)
- `stock_alerts` (ingredient_id, type: `low_stock` | `out_of_stock` | `expiring` | `unusual_movement`, status, resolved_at)

Invariant: `ingredients.qty_on_hand = sum(inventory_movements.qty)`, checked by a test and by a reconciliation report.

### 4.4 Sales
- `sales` (branch_id, sale_no (per-business sequence, e.g. `BB-000123`), business_date, cashier_id, status: `open` | `completed` | `voided` | `refunded` | `partially_refunded`, subtotal, discount_total, tax_total, rounding_adjustment, total, payment_status, idempotency_key unique per business, journal_entry_id, voided_by, void_reason)
- `sale_items` (sale_id, product_id, product_name_snapshot, quantity, unit_price, line_discount, tax_amount, line_total, `unit_cost_snapshot`, recipe_id_used)
- `payments` (sale_id, method: `cash` | `duitnow_qr` | `card` | `online_transfer` | `other`, amount, tendered, change_given, reference, status)
- `refunds` (sale_id, refund_no, amount, reason, restock bool, approved_by, journal_entry_id, idempotency_key)
- `refund_items` (refund_id, sale_item_id, quantity, amount)
- `discounts` (optional preset discounts: name, type percent | fixed, requires_approval)

Snapshots: product name, unit price and unit cost are copied onto `sale_items` so history never changes when the menu or costs change.

### 4.5 Suppliers and purchasing
- `suppliers` (name, contact_person, phone, email, address, payment_terms_days, deleted_at)
- `supplier_ingredients` (supplier_id, ingredient_id, last_price, supplier_sku): products supplied and price tracking
- `purchase_orders` (supplier_id, po_no, status: `draft` | `sent` | `partially_received` | `received` | `cancelled`, order_date, expected_date, total)
- `purchase_order_items` (po_id, ingredient_id, qty, unit_price, qty_received)
- `goods_receipts` + `goods_receipt_items` (receiving against a PO, creates stock_in movements and batches)
- `supplier_invoices` (supplier_id, po_id, invoice_no, invoice_date, due_date, amount, amount_paid, status, attachment_path, journal_entry_id)
- `supplier_payments` (invoice_id, amount, method, paid_at, journal_entry_id)
- `price_history` (ingredient_id, supplier_id, unit_price, recorded_at): fed by goods receipts

### 4.6 Expenses
- `expense_categories` (name, `expense_account_id`, is_system). Seeded with the PRD list: Ingredients, Rent, Electricity, Water, Salaries, Packaging, Transportation, Maintenance, Marketing, Miscellaneous.
- `expenses` (expense_no, name, category_id, amount, tax_amount, expense_date, payment_method, paid_from_account_id, supplier_id, description, receipt_path, status: `draft` | `pending_approval` | `approved` | `rejected` | `posted` | `reversed`, approved_by, journal_entry_id)

"Ingredients" bought through the expense form should normally go through stock-in instead, so they land in Inventory rather than straight to expense. The expense form will warn and offer the stock-in flow.

### 4.7 Accounting
- `accounts` (code, name, type: `asset` | `liability` | `equity` | `revenue` | `expense`, subtype (e.g. `current_asset`, `non_current_asset`, `contra_asset`, `cost_of_sales`, `operating_expense`, `other_income`, `contra_revenue`), normal_balance `debit` | `credit`, parent_id, is_system, is_active, cash_flow_category (`cash`, `operating`, `investing`, `financing`)), unique (business_id, code)
- `accounting_periods` (start_date, end_date, status: `open` | `closed`): posting into a closed period is rejected
- `journal_entries` (entry_no, entry_date, description, source_type (`sale`, `refund`, `void`, `expense`, `stock_in`, `adjustment`, `waste`, `supplier_invoice`, `supplier_payment`, `payroll`, `manual`, `opening`, `reversal`), source_id, status: `draft` | `posted`, posted_at, posted_by, reverses_entry_id, reversed_by_entry_id, idempotency_key)
- `journal_entry_lines` (entry_id, account_id, debit, credit, description, line_no), with `CHECK (debit >= 0 AND credit >= 0 AND (debit = 0) <> (credit = 0))`

Integrity rules, enforced in the database:
1. A deferred constraint trigger rejects any posted entry where `sum(debit) <> sum(credit)` or that has fewer than two lines.
2. A trigger blocks `UPDATE`/`DELETE` on posted entries and their lines. The only allowed change is setting `reversed_by_entry_id` from inside `reverse_journal_entry()`.
3. Posting date must fall in an open period.

Ledger reads come from a view `v_ledger` (lines joined to posted entries) and a function `account_balances(business_id, as_of_date)`. A materialised balance table can be added later if performance needs it.

### 4.8 Employees and payroll (out of scope)
Dropped from the plan on 13 Dec 2026 to keep the app focused on accounting. The design below is kept for reference only.

- `employees` (employee_no, full_name, phone, email, position, employment_status, date_joined, pay_type `monthly` | `hourly`, monthly_salary, hourly_rate, user_id (nullable link to a login), deleted_at)
- `shifts` (employee_id, branch_id, starts_at, ends_at, role_note)
- `attendance` (employee_id, shift_id, clock_in, clock_out, source `self` | `manager`, notes)
- `payroll_rules` (business-level: standard hours per day/week, overtime multiplier, rounding)
- `payroll_runs` (period_start, period_end, status `draft` | `approved` | `paid`, journal_entry_id)
- `payroll_records` (run_id, employee_id, regular_hours, overtime_hours, gross_pay, deductions jsonb, employer_contributions jsonb, net_pay)
- `statutory_contribution_rates` (EPF, SOCSO, EIS tables, effective dates). Empty by default and switched off until the owner configures them, as the PRD requires. See Q5.

### 4.9 Audit, alerts, AI
- `audit_logs` (business_id, actor_id, action, table_name, record_id, old_data jsonb, new_data jsonb, ip/user_agent where available, created_at). Insert-only, written by a generic trigger on sensitive tables and explicitly by every posting RPC.
- `notifications` (user_id, business_id, type, payload, read_at)
- `assistant_conversations` / `assistant_messages` (optional, for AI chat history)

---

## 5. Chart of accounts (default seed)

Built from the PRD list, expanded with the restaurant-relevant entries from the attached asset, expense, liability and equity reference lists. Codes leave gaps so owners can add accounts. Accounts marked † are system accounts used by posting functions and cannot be deleted (they can be renamed).

**1000 Assets (normal debit)**

| Code | Account | Notes |
|---|---|---|
| 1000 | Cash on Hand † | cash drawer takings |
| 1010 | Petty Cash | |
| 1020 | Cash Float | opening float in drawers |
| 1100 | Bank Account † | current account |
| 1110 | Payment Clearing: Card † | card sales until settled to bank |
| 1120 | Payment Clearing: DuitNow / e-Wallet † | until settled |
| 1200 | Accounts Receivable (Trade Debtors) † | credit/catering sales |
| 1300 | Inventory: Food Ingredients † | |
| 1310 | Inventory: Beverages | |
| 1320 | Inventory: Packaging | |
| 1400 | Prepaid Rent | |
| 1410 | Prepaid Expenses | |
| 1420 | Deposits Paid (rental, utilities) | |
| 1500 | Kitchen Equipment | non-current |
| 1510 | Furniture and Fittings | |
| 1520 | Computers and POS Hardware | |
| 1530 | Renovation / Leasehold Improvements | |
| 1540 | Motor Vehicles | |
| 1590 | Accumulated Depreciation † | contra-asset, normal credit |

**2000 Liabilities (normal credit)**

| Code | Account | Notes |
|---|---|---|
| 2000 | Accounts Payable (Trade Payables) † | supplier invoices |
| 2100 | Accrued Expenses | |
| 2110 | Salaries Payable † | |
| 2200 | SST Payable (Sales and Service Tax) † | the PRD's "Tax Payable" |
| 2210 | Income Tax Payable | |
| 2300 | EPF Payable | |
| 2310 | SOCSO Payable | |
| 2320 | EIS Payable | |
| 2400 | Customer Deposits / Unearned Revenue | catering deposits, vouchers |
| 2500 | Short-term Loans | |
| 2600 | Long-term Loans | non-current |

**3000 Equity (normal credit)**

| Code | Account | Notes |
|---|---|---|
| 3000 | Owner's Capital † | |
| 3100 | Owner's Drawings † | contra-equity, normal debit |
| 3200 | Retained Earnings † | year-end close target |
| 3900 | Opening Balance Equity † | used only by the opening-balances wizard |

**4000 Revenue (normal credit)**

| Code | Account | Notes |
|---|---|---|
| 4000 | Food Sales † | burgers, fries, add-ons |
| 4100 | Beverage Sales † | |
| 4200 | Other Revenue | delivery fees, catering |
| 4800 | Sales Discounts † | contra-revenue, normal debit |
| 4900 | Sales Returns and Allowances † | contra-revenue, matches the P&L format "Less: Sales returns" |

**5000 Cost of sales (normal debit)**

| Code | Account | Notes |
|---|---|---|
| 5000 | Cost of Goods Sold: Food † | |
| 5010 | Cost of Goods Sold: Beverages † | |
| 5020 | Cost of Goods Sold: Packaging | |
| 5100 | Inventory Waste and Spoilage † | |
| 5110 | Inventory Shrinkage / Stock Count Variance † | |

**6000 Operating expenses (normal debit)**

| Code | Account |
|---|---|
| 6000 | Rent Expense |
| 6100 | Electricity Expense |
| 6110 | Water Expense |
| 6120 | Gas Expense |
| 6130 | Telephone and Internet |
| 6200 | Salary Expense † |
| 6210 | Wages (part-time / hourly) |
| 6220 | Overtime Expense |
| 6230 | Employer EPF Contributions |
| 6240 | Employer SOCSO / EIS Contributions |
| 6250 | Staff Welfare and Meals |
| 6300 | Marketing and Advertising |
| 6400 | Transportation and Delivery |
| 6410 | Fuel |
| 6500 | Repairs and Maintenance |
| 6510 | Cleaning and Pest Control |
| 6600 | Packaging Expense (non-inventoried) |
| 6700 | Merchant / Card Processing Fees † |
| 6710 | Bank Charges |
| 6720 | Delivery Platform Commission |
| 6800 | Licences and Permits |
| 6810 | Insurance |
| 6820 | Professional and Accounting Fees |
| 6830 | Printing and Stationery |
| 6840 | Software Subscriptions |
| 6900 | Depreciation Expense |
| 6990 | Other Expenses † |

**7000 Other income and expenses**

| Code | Account |
|---|---|
| 7000 | Other Income |
| 7100 | Interest Expense |
| 7200 | Rounding Adjustment † (cash rounding to 5 sen) |

Expense categories map to these accounts (Ingredients → 1300 via stock-in, or 5000 if bought for immediate use; Rent → 6000; Electricity → 6100; Water → 6110; Salaries → 6200; Packaging → 6600 or 1320; Transportation → 6400; Maintenance → 6500; Marketing → 6300; Miscellaneous → 6990).

---

## 6. Posting rules (how operations hit the ledger)

Each row is one RPC, one database transaction, one balanced journal entry.

### 6.1 `complete_sale(payload, idempotency_key)`
1. If a sale with this idempotency key exists, return it unchanged (no second posting, no second stock deduction).
2. Lock and recompute prices from `products` on the server. Client totals are only a preview; a mismatch is rejected so the cashier sees the new price.
3. Compute subtotal, discount, tax, cash rounding and total (section 7).
4. Validate payments sum to the total (cash may exceed the total; change is recorded).
5. For each item with inventory tracking, explode the active recipe (plus modifiers) to ingredient quantities, insert `sale_consumption` movements at the current `avg_unit_cost`, and decrement `qty_on_hand` (row-locked). Negative stock policy is a setting: warn by default, block optionally (Q4).
6. Post the journal entry:
   - Dr Cash on Hand / Card Clearing / DuitNow Clearing (per payment method)
   - Dr Sales Discounts (if any)
   - Cr Food Sales / Beverage Sales (per category's revenue account, at gross price)
   - Cr SST Payable (if tax applies)
   - Dr/Cr Rounding Adjustment (if any)
   - Dr COGS: Food / Beverages; Cr Inventory (total recipe cost)
7. Write the audit log and any low-stock alerts crossed by this sale.

Cancelled or abandoned carts never call this function, so they never consume inventory. An `open` sale (e.g. a held order) posts nothing until completed.

### 6.2 `void_sale(sale_id, reason, approver)`
Same business date, before end-of-day close. Posts an exact reversal of the sale entry and reverses all its inventory movements (ingredients were not actually used, or the policy says so). Sale status becomes `voided`.

### 6.3 `refund_sale(sale_id, items, restock, reason, approver, idempotency_key)`
- Dr Sales Returns and Allowances, Dr SST Payable (tax portion); Cr Cash / Bank (refund method)
- If restocked per the configured policy: insert `refund_return` movements at the original unit cost snapshot and post Dr Inventory, Cr COGS. If not restocked (food already made), no inventory entry; the original COGS stands.
- Default policy: burgers and made-to-order food are not restocked; sealed items (canned drinks) are. Configurable per category.

### 6.4 `receive_stock(...)` (goods receipt, with or without a PO)
- Updates the weighted average cost: `new_avg = (old_qty × old_avg + in_qty × in_cost) / (old_qty + in_qty)`.
- Dr Inventory; Cr Accounts Payable (on credit) or Cr Cash/Bank (paid now).
- Creates a batch for expiry tracking and a price history row.

### 6.5 `record_supplier_invoice` / `pay_supplier`
- Invoice not tied to a receipt (e.g. services): Dr expense account; Cr Accounts Payable.
- Payment: Dr Accounts Payable; Cr Cash/Bank. Outstanding = invoice amount − payments; this feeds "Pending Supplier Payments" on the dashboard.

### 6.6 `adjust_stock` / `record_waste` / `transfer_stock`
- Count variance (loss): Dr Inventory Shrinkage; Cr Inventory. Gain: reverse.
- Waste and spoilage: Dr Inventory Waste and Spoilage; Cr Inventory.
- Transfer between branches (later phase): no P&L effect; paired movements, optional inter-branch entry.
- Every adjustment needs a reason; large adjustments (over a configurable value) need manager approval and raise an `unusual_movement` alert.

### 6.7 `post_expense(expense_id)` (after approval)
- Dr expense account (by category); Dr SST input if claimable (normally not for SST, so off by default); Cr Cash / Bank / Accounts Payable.
- Rejecting or editing an expense is only possible before posting. After posting, `reverse_expense` posts a reversal and the expense can be re-entered.

### 6.8 `post_payroll_run(run_id)`
- Dr Salary Expense / Wages / Overtime; Dr employer contribution expenses (if configured)
- Cr Salaries Payable (net pay); Cr EPF/SOCSO/EIS Payable (if configured)
- Paying salaries: Dr Salaries Payable; Cr Bank.

### 6.9 `post_manual_journal` / `reverse_journal_entry`
- Owner (or permitted manager) can post manual entries for things like owner's capital, drawings, depreciation, loan repayments, opening balances.
- Reversal creates a new entry with debits and credits swapped, linked both ways. The original stays visible.

### 6.10 Period close
- Month-end: lock the period (no back-dated posting).
- Year-end: a closing entry moves revenue and expense balances to Retained Earnings.

### 6.11 Cost basis
Weighted average cost per ingredient (simple, accurate enough for a restaurant, and easy to explain). Product cost = sum of recipe quantities × current average cost; shown live on the product screen as theoretical food cost and margin.

---

## 7. Calculation rules

All in `Decimal`, rounded half-up to 2 dp at defined points only (line totals, tax, totals), never in between.

| Figure | Rule |
|---|---|
| Line amount | `unit_price × qty` |
| Subtotal | sum of line amounts |
| Discount | line discounts + order discount, never more than subtotal |
| Tax | configurable: off, or SST at the configured rate, prices tax-exclusive or tax-inclusive (Q3). Computed on (subtotal − discount) |
| Total | `subtotal − discount + tax ± cash rounding` |
| Cash rounding | cash payments rounded to the nearest 5 sen (Malaysian rounding mechanism); difference posted to 7200. Electronic payments are not rounded |
| Current stock | `opening + stock in − stock out ± adjustments` = `sum(inventory_movements.qty)` |
| Gross profit | `net revenue − COGS` (net revenue = revenue − discounts − returns) |
| Net profit | `gross profit − operating expenses + other income − other expenses` |
| Food cost % | `COGS ÷ food sales revenue × 100`; shows "—" when revenue is 0 |
| Profit margin | `net profit ÷ revenue × 100`; "—" when revenue is 0 |

**Estimated vs accounting profit.** The dashboard labels figures clearly:
- *Estimated (operational)*: today's sales minus recipe-based COGS minus expenses recorded today. Fast, available immediately.
- *Accounting (posted ledger)*: from `journal_entry_lines`, period-correct, includes accruals, payroll, depreciation and adjustments. Used by the P&L and balance sheet.

Both come from database records; neither is hardcoded.

---

## 8. Reports

Each report is a Postgres function taking `(business_id, date_from, date_to, branch_id?)` and returning rows. Flutter renders them in a table with date-range filter, CSV export, PDF export and print view. Financial statements follow the layouts in the attached study guide:

| Report | Source | Layout notes |
|---|---|---|
| Daily / Weekly / Monthly Sales | sales, sale_items, payments | by hour/day, by payment method, by cashier |
| Product Performance | sale_items | qty, revenue, theoretical cost, margin, rank |
| Expense Report | expenses | by category, by supplier, by status |
| Inventory Report / Valuation | ingredients | qty on hand × avg cost; low stock; expiring batches |
| Stock Movement Report | inventory_movements | by ingredient, type, date |
| Supplier Payment Report | supplier_invoices, payments | outstanding, ageing (0–30, 31–60, 60+) |
| General Journal | journal entries | Date, Particulars, Folio (account code), Debit (RM), Credit (RM) |
| General Ledger | v_ledger | per account, debit left / credit right, running balance |
| Trial Balance | account_balances | Account, Debit (RM), Credit (RM), Total; must balance |
| Statement of Profit or Loss | ledger | Revenue, less returns, net revenue, less cost of sales, gross profit, other income, expenses, profit/(loss) |
| Statement of Financial Position | ledger | non-current assets less accumulated depreciation, current assets, equity (capital + profit − drawings), non-current and current liabilities |
| Statement of Changes in Equity | ledger | opening capital, additional capital, profit, drawings, closing capital |
| Statement of Cash Flows | ledger, by `cash_flow_category` | direct method: operating (received from customers, paid to suppliers and employees), investing, financing; reconciles to Cash + Bank movement |

Reconciliation checks run as tests and as an in-app "Books health" page: trial balance totals equal; P&L profit equals the change in retained earnings + current-year profit on the balance sheet; inventory GL balance equals inventory valuation report; AR/AP control accounts equal their sub-ledgers.

---

## 9. AI business assistant (Phase 7, optional)

- Supabase Edge Function `assistant` calls the Claude API with tool use. The API key lives in Edge Function secrets, never in the app.
- Tools are thin wrappers over the same read-only report RPCs (sales summary, product performance, expense breakdown, low stock, P&L comparison). They run with the **caller's JWT**, so RLS and role permissions apply: a cashier's assistant cannot see financial reports.
- The model may only quote figures returned by tools; the system prompt requires it, and responses include the date range and report the numbers came from. Calculations such as month-over-month change are done in SQL, not by the model.
- Model choice and cost to confirm at that phase (check current Claude models and pricing then).

---

## 10. Phased roadmap

The PRD's phase order is kept, with one change: the **ledger core** (chart of accounts, journal tables, balance rules, posting helper) moves into Phase 1, because sales and expenses in Phase 2 must post balanced entries from day one. The full accounting UI and statements stay in Phase 4.

Each phase ends with a working, tested slice: UI, RPC, RLS, validation, tests, and a manual run-through on Android and Windows. Nothing is marked done while it is only a mock-up.

### Phase 0: Project setup (small)
- Decide open questions Q1–Q2 (platforms, app name).
- Add `supabase/` with Supabase CLI (local stack via Docker for dev and tests).
- Add core packages, lints, folder structure, theme tokens, responsive shell with empty pages.
- CI (GitHub Actions): `flutter analyze`, `flutter test`, `supabase db reset` + pgTAP.

**Done when:** app runs on Android and Windows against local Supabase; CI green.

### Phase 1: Foundation
- Auth: sign up (asks for a shop; the app admin approves it, which creates business + owner), sign in, sign out, password reset, invite staff by email, accept invite.
- `businesses`, `business_members`, roles, permissions, `has_permission()`, RLS template applied to every table.
- Ledger core: `accounts` seeded from section 5, `journal_entries`, lines, balance and immutability triggers, `post_journal()` internal helper, `accounting_periods`.
- Audit log trigger.
- Dashboard skeleton wired to a `dashboard_summary()` RPC (returns zeros on a new business, real numbers as data arrives).
- Seed script for a demo business ("eazyAccounting Demo, Shah Alam") with 3 users, one per role.

**Done when:** pgTAP proves a user of business A cannot read or write business B's rows for every table; an unbalanced journal cannot be posted; posted lines cannot be edited.

### Phase 2: Core operations
- Products and categories CRUD with images (Storage), SKU uniqueness, deactivate vs delete rules.
- POS screen (tablet-first) and `complete_sale` with idempotency, payments (Cash, DuitNow QR, Card, Online Transfer, Other), discounts, SST, cash rounding, receipt view/print.
- Sales history: search, date filter, detail view; cashiers see only their own.
- Void and refund with approval (inventory part completes in Phase 3).
- Expenses: create, categories, receipt upload, approval flow, `post_expense`, history with search/filter.
- Dashboard: today's sales, orders, expenses, top product, daily sales trend.

**Done when:** a cashier can ring up a sale on Android, retrying the same request does not duplicate it, totals match hand-calculated test cases, and the trial balance balances after a day of demo sales and expenses.

### Phase 3: Inventory
- Units and conversions, ingredients CRUD, opening stock (posts Dr Inventory, Cr Opening Balance Equity).
- Recipes (versioned) with live theoretical cost and margin per product.
- Stock in (without PO for now), stock adjustment / count, waste, movement history.
- Automatic recipe deduction inside `complete_sale`; refund restock policy; void reversal.
- Expiry batches, low stock / out of stock / expiring alerts, dashboard low-stock card.

**Done when:** selling 10 Beef Burgers deducts exactly 10 patties, 10 buns, 10 cheese slices, 200 g lettuce and 150 g sauce; a retried sale deducts once; a cancelled cart deducts nothing; Inventory GL balance equals the valuation report.

### Phase 4: Accounting
- Chart of accounts screen (add, rename, deactivate; system accounts protected).
- Manual journal entries (draft → post), reversal, general journal view.
- General ledger per account, trial balance, P&L, balance sheet, changes in equity, cash flow (formats in section 8).
- Accounts receivable (credit/catering sales, receipts) and accounts payable views.
- Period locking and year-end close.
- Opening balances wizard for businesses migrating from another system.

**Done when:** for the seeded demo month, P&L net profit equals the equity movement on the balance sheet, the balance sheet balances, and cash flow closing cash equals the Cash + Bank ledger balance.

### Phase 5: Suppliers and customers (payables and receivables)
- Suppliers CRUD, supplier–ingredient price history.
- Purchase orders, goods receipts (partial receiving), supplier invoices (price differences posted to cost of goods sold), payments, outstanding and ageing.
- Customers who buy on credit (catering, corporate orders): invoices with SST posted to Accounts Receivable, payments received, outstanding and ageing by days past due.
- Out of scope (decided 13 Dec 2026): employee management, rostering, attendance and payroll. Wages are recorded as expenses or manual journals.

**Done when:** PO → receipt → invoice → payment leaves AP at zero and stock and average cost correct; a credit invoice → payment leaves AR at zero with revenue and SST posted correctly.

### Phase 6: Analytics and reports
- All reports in section 8 with date filters, CSV, PDF and print.
- Remaining dashboard charts (monthly revenue, expense breakdown, profit trend, product distribution) and quick actions.
- Books health page.

**Done when:** every report exports to CSV and PDF on Android and Windows, and exported totals match on-screen totals.

### Phase 7: Advanced
- AI assistant (section 9).
- In-app notifications (and optionally push).
- Multi-branch: branch switcher, stock transfers, per-branch reports.
- Advanced analytics (hour-of-day heatmap, menu engineering matrix: popularity vs margin).
- Possible later: offline POS queue (Q6), e-invoicing (Q7).

---

## 11. Testing strategy

| Layer | Tool | What it covers |
|---|---|---|
| Domain (Dart) | `flutter test` unit tests | cart totals, discounts, SST inclusive/exclusive, 5-sen rounding, margins with zero denominators, unit conversions, validators |
| Database | pgTAP via `supabase test db` | RLS isolation per table and role; journal balance trigger; immutability; each posting RPC's journal lines; idempotency (call twice, one result); stock deduction per recipe; refund restock policies; closed-period rejection; reconciliation invariants |
| Repositories | unit tests with `mocktail` | Postgres error code → typed failure mapping |
| Widgets | widget tests + a few golden tests | loading/empty/error states, POS cart, responsive shell at 3 widths, role-filtered navigation |
| End-to-end | `integration_test` against local Supabase | sign in as cashier → sell → manager refunds → owner sees P&L; run on Windows in CI, Android emulator locally |
| Accounting scenarios | scripted SQL scenario + expected statements | a full demo month (opening capital, purchases, 500 sales, expenses, payroll, waste, one refund) with hand-checked trial balance, P&L and balance sheet as fixtures |

Acceptance criteria from the PRD map to tests as follows: secure login and permissions (pgTAP RLS + E2E), sales accuracy (domain + RPC tests), expenses (RPC + E2E), inventory and recipes (RPC tests), balanced journals (trigger tests), P&L reconciles (scenario test), isolation (RLS tests), dashboard from data (RPC test against seeded data), export (widget + manual), audit logs (trigger tests), desktop and mobile (responsive widget tests + manual runs).

---

## 12. Open questions for the owner

Defaults in brackets are what the plan assumes if no answer is given.

1. **Platforms.** The PRD says responsive web; the project targets Android and Windows. Add Flutter web as well? [Build Android + Windows first, keep layouts responsive, add web in Phase 6 if wanted.]
2. **Name.** Decided 2026-12-13: the app is called eazyAccounting (display name). The Dart package stays `eazy_accounting`.
3. **SST.** Is the business SST-registered, and are menu prices tax-inclusive or exclusive? [Tax off by default; configurable rate and inclusive/exclusive in Settings. The rate is not hardcoded; confirm the current F&B service tax rate with your accountant when enabling it.]
4. **Negative stock.** When a sale needs more of an ingredient than the system thinks is on hand, warn or block? [Warn and allow, raise an alert; a kitchen should not stop serving because a count is off.]
5. **Payroll statutory deductions.** Should EPF, SOCSO, EIS and PCB be calculated in-app? [Decided: payroll is out of scope.]
6. **Offline POS.** Must the POS keep selling when the internet drops? [Online-only in the MVP. Idempotency keys already make a later offline queue safe to add.]
7. **E-invoicing.** Malaysia is phasing in LHDN e-invoicing (MyInvois). Is it in scope? [Out of scope for this plan; flag for after Phase 6 once your turnover band and timeline are confirmed.]
8. **Supabase project.** One hosted project for production plus local Docker for development? [Yes; a second hosted "staging" project is optional.]
9. **Card / DuitNow settlement.** Do card and DuitNow payments land in the bank daily, net of fees? [Use clearing accounts and a simple "settlement" entry that books the merchant fee.]

---

## 13. Risks

| Risk | Mitigation |
|---|---|
| Logic duplicated between Dart preview and SQL posting drifts | Server is authoritative; a shared set of test cases (JSON fixtures) runs against both |
| RLS mistakes leak data across businesses | One policy template per table, generated in migrations; pgTAP test per table that fails if a new table lacks RLS |
| POS latency on poor connections | One RPC call per sale, small payloads, idempotent retry with backoff |
| Recipe or cost changes rewrite history | Versioned recipes and cost snapshots on sale items |
| Scope (the PRD is large) | Strict phase gates; each phase ships usable value; Phase 7 is optional |
| Tax and payroll rules change | Rates in configuration tables with effective dates, never in code |
