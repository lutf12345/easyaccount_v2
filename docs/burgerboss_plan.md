# BurgerBoss migration plan

Turn the current double-entry coursework app into **BurgerBoss**: a burger-shop management app that a
non-accountant can run day to day, with the full accounting cycle still underneath.

Inputs: `BurgerBoss_Product_Brief.md`, the account reference lists (assets / expenses / liabilities /
equity) and `Accounting_Formats_Study_Guide.pdf`.

---

## 0. Guiding rules

1. **The journal stays the single source of truth.** Sales, expenses, stock purchases and stock usage are
   operational records that *post* journal entries through database RPCs, in one transaction. Ledger, trial
   balance and statements stay derived from `journal_lines` and are never stored.
2. **Non-accountants never have to type a debit or credit.** Everyday screens speak in "money in / money
   out / paid from / what for". Every automatic entry has a collapsible "Accounting entry" panel showing the
   Dr/Cr lines, so the coursework side stays visible.
3. **Accountant tools stay, moved behind "Books".** Manual journal, ledger, trial balance, worksheet,
   statements and year-end closing remain available but are no longer the first thing a cashier sees.
4. Existing pattern: View → ViewModel → Repository → Services, `MyResponse`, money as int sen in Dart,
   `numeric(18,2)` in DB, en/ms strings via gen-l10n.

---

## 1. Decisions

Confirmed 2026-11-30: D1 sole proprietor, D2 perpetual inventory, D4 **wipe test data** (no data
migration of old journal entries; existing companies are deleted and re-created through setup). Others: defaults below.

| # | Decision | Recommended | Why |
|---|---|---|---|
| D1 | Business type | **Sole proprietor** (Capital, Drawings, Income Summary) | Study guide's SOFP and SOCE use Capital / Drawings; existing closing RPC already does this. Company items (share capital, dividends, reserves) go into the template library only. |
| D2 | Inventory method | **Perpetual, weighted-average cost.** Buying stock: Dr Inventory. Each sale: Dr Cost of sales / Cr Inventory from recipe × average cost. Wastage and stock-take differences: Dr Inventory shrinkage / Cr Inventory. | Brief §3.3 and §10 say purchases must not become cost of sales on purchase day. "Purchases / Purchase returns / Carriage inward" stay in the template library for periodic-method exercises. |
| D3 | Discounts | POS promo discounts reduce revenue (**Sales discounts**, contra-revenue). **Discount allowed** (expense, per your list) only for credit-customer settlement discounts. | Matches the list and the P&L format ("Less: Sales returns and allowances"). |
| D4 | Existing data | **Keep and reclassify** existing accounts and posted entries (journal lines reference account ids, so renumbering is safe). Optionally a "Load BurgerBoss demo data" action for a fresh company. | No history lost. *I could not inspect the live DB (direct DB access was blocked), so confirm what's there.* |
| D5 | MVP scope | Milestones M1–M6 below. Suppliers/PO/AP, employees/payroll, AI assistant later. | Brief §5 MVP list. |
| D6 | Roles | Add `manager`, `cashier`, `inventory_staff` to `member_role` now; enforce in RLS and hide tabs by role. Real multi-user needs company invites (still open in roadmap). | Brief §6. |
| D7 | Platform / POS / offline | Built-in simple POS screen, online only, single branch. | Brief §12 open questions; simplest coursework-safe answer. |

---

## 2. Database changes

### Migration A — account classification (`…_account_classification.sql`)

The 5 `account_type` values are not enough for the required statement formats.

```sql
create type public.account_subtype as enum (
  -- asset
  'current_asset', 'non_current_asset', 'intangible_asset', 'long_term_investment',
  -- liability
  'current_liability', 'non_current_liability',
  -- equity
  'capital', 'drawings', 'income_summary', 'share_capital', 'reserve', 'retained_earnings', 'dividends',
  -- revenue
  'sales', 'sales_contra', 'other_income',
  -- expense
  'cost_of_sales', 'operating_expense', 'finance_cost', 'tax_expense'
);
create type public.cash_flow_activity as enum ('operating', 'investing', 'financing');

alter table public.accounts
  add column subtype            public.account_subtype,            -- backfilled, then NOT NULL
  add column is_cash            boolean not null default false,    -- cash & cash equivalents
  add column cash_flow_activity public.cash_flow_activity,         -- override; null = derive from subtype
  add column system_key         text,                              -- 'cash_drawer','bank','sales','cogs','inventory',…
  add constraint accounts_subtype_matches_type check (…subtype belongs to type…);
create unique index on public.accounts (company_id, system_key) where system_key is not null;
```

- `system_key` lets RPCs find "the cash drawer account" or "the sales account" without hard-coded codes.
  System accounts can be renamed but not deleted or retyped (trigger).
- Contra accounts stay as they are: `normal_balance` opposite to the type's natural side.

**`account_templates`** (global, read-only to `authenticated`): every account from your four lists
(~170 rows) with `type`, `subtype`, `normal_balance`, `default_code`, `name_en`, `name_ms`, `plain_hint`,
`group` (e.g. "Current assets"). The "Add account" UI picks from this list.

**Data in the same file (D4: wipe)**
1. Delete all test data: companies cascade to members, accounts, journal entries/lines, fiscal years.
   Auth users stay; on next login they go through company setup again.
2. Replace `seed_default_accounts()` with the burger-shop chart (§3).
3. `subtype` is `NOT NULL` from the start.

### Migration B — operations core (`…_burgerboss_operations.sql`)

All tables carry `company_id`, `created_by`, `created_at`, RLS by company role, money `numeric(18,2)`,
quantities `numeric(14,3)`.

| Table | Key columns | Notes |
|---|---|---|
| `payment_methods` | name, kind (`cash`,`duitnow_qr`,`card`,`bank_transfer`,`ewallet`), `account_id`, active | Cash → Cash on hand; DuitNow → Bank; Card → Card settlement receivable. |
| `product_categories` | name, sort | Burgers, Sides, Drinks, Add-ons |
| `products` | category_id, name, price, active, image_path | Selling price. |
| `inventory_items` | name, unit (`unit`,`pack`,`kg`,`g`,`l`,`ml`), min_level, qty_on_hand, avg_unit_cost, inventory_account_id | `qty_on_hand` / `avg_unit_cost` maintained only by RPCs. |
| `recipes` | product_id, inventory_item_id, qty | Bill of materials: 1 Beef Burger = 1 bun + 1 patty + 1 cheese. |
| `stock_movements` | item_id, kind (`opening`,`purchase`,`sale`,`waste`,`adjustment`,`return`), qty (±), unit_cost, source_type, source_id, journal_entry_id, reason | Append-only history. |
| `stock_purchases` / `stock_purchase_items` | date, supplier_name, paid_from (payment method or "owe supplier"), receipt_path / item_id, qty, unit_cost | Credit purchases → Trade payables. Full suppliers/PO later. |
| `sales` | number, sold_at, status (`completed`,`voided`,`refunded`), subtotal, discount, total, cashier_id, void_reason, journal_entry_id, cogs_entry_id | |
| `sale_items` | sale_id, product_id, name snapshot, qty, unit_price, line_total, unit_cost snapshot | |
| `sale_payments` | sale_id, payment_method_id, amount | Split payment allowed. |
| `expense_categories` | name_en, name_ms, icon, account_id, needs_approval | Rent, Electricity, Water, Gas, Salaries, Delivery, Repairs, … mapped to expense accounts. |
| `expenses` | date, category_id, amount, paid_from_method_id (or "not paid yet" → Accrued expenses), note, receipt_path, journal_entry_id, status | |
| `owner_transactions` | kind (`capital_in`,`drawing`), amount, method_id, journal_entry_id | Plain "Put money in / Take money out". |
| `audit_logs` | actor, action, table, record_id, before jsonb, after jsonb, reason | Filled by triggers on sales void/refund, stock adjustments, price changes, account changes, journal reversals. |

`journal_entries` gains `source_type text` (`manual`,`sale`,`sale_cogs`,`expense`,`stock_purchase`,
`stock_adjustment`,`owner`, `opening`) and `source_id uuid`. Auto entries cannot be edited or reversed
from the journal screen, only by voiding the source record.

Storage bucket `receipts` (private, path `company_id/…`, RLS by membership).

**RPCs** (security definer, membership-checked, single transaction, reuse existing post logic):

| RPC | Does |
|---|---|
| `record_sale(items, discount, payments)` | Insert sale + items + payments; post **Dr cash/bank/card per payment, Dr Sales discounts / Cr Sales**; deduct stock via recipes at average cost; post **Dr Cost of sales / Cr Inventory**. Rejects if payments ≠ total. Negative stock allowed but flagged (brief: stock is not always accurate). |
| `void_sale(sale_id, reason)` | Reverse both entries, return stock, audit log. Same-day only for cashier; manager any open-year date. |
| `record_expense(…)` | Post **Dr expense account / Cr paid-from** (or Cr Accrued expenses). |
| `pay_accrued_expense(…)` | Dr Accrued expenses / Cr cash. |
| `record_stock_purchase(…)` | Stock movements in, recompute weighted average, post **Dr Inventory / Cr cash or Trade payables**. |
| `record_stock_adjustment(item, qty, kind, reason)` | Waste / count difference: **Dr Inventory shrinkage / Cr Inventory** (or reverse for a gain). |
| `record_owner_transaction(…)` | Capital: Dr cash / Cr Capital. Drawing: Dr Drawings / Cr cash. Also drawings of stock. |
| `setup_opening_balances(…)` | Onboarding: opening cash, bank, stock, equipment, loans → one opening entry, balanced against Capital. |
| `cash_flow_statement(from, to)` | Direct method: every line on an `is_cash` account, classified by counterpart accounts' activity (proportional split for mixed entries). Transfers between cash accounts excluded. |
| `dashboard_summary(date)`, `sales_report(from,to,group_by)`, `low_stock_items()`, `expense_report(from,to)` | Read models for the dashboard and reports. |

Existing RPCs (`account_ledger`, `trial_balance`, `close_fiscal_year`) stay. Closing must skip nothing
new because all new accounts are ordinary revenue/expense/equity accounts.

### Migration C — roles (`…_roles.sql`)

Add enum values `manager`, `cashier`, `inventory_staff`; update every RLS policy with an explicit role
matrix (cashier: sales insert + own sales read; inventory_staff: stock tables; accountant: books + reports;
manager: everything except members/settings; owner: all).

---

## 3. Burger-shop starter chart

Seeded for new companies, added to existing ones. Everything else from your lists is in `account_templates`.

| Code | Account | Subtype | Notes |
|---|---|---|---|
| 1000 | Cash on Hand (cash drawer) | current_asset | cash, `cash_drawer` |
| 1010 | Cash Float | current_asset | cash |
| 1020 | Petty Cash | current_asset | cash |
| 1100 | Bank Account | current_asset | cash, `bank` (DuitNow lands here) |
| 1110 | Card Settlement Receivable | current_asset | card sales until bank payout |
| 1200 | Trade Receivables | current_asset | |
| 1210 | Allowance for Doubtful Debts | current_asset | contra |
| 1300 | Inventory – Ingredients | current_asset | `inventory` |
| 1310 | Inventory – Packaging | current_asset | |
| 1400 | Prepaid Rent | current_asset | |
| 1410 | Prepaid Insurance | current_asset | |
| 1420 | Deposits Paid | current_asset | rent / utility deposits |
| 1500 / 1510 | Kitchen Equipment / Acc. Depreciation | non_current_asset | contra on 1510 |
| 1600 / 1610 | Furniture & Shop Fittings / Acc. Depreciation | non_current_asset | |
| 1700 / 1710 | Motor Vehicles / Acc. Depreciation | non_current_asset | |
| 1800 / 1810 | Computer & POS Hardware / Acc. Depreciation | non_current_asset | |
| 1850 / 1860 | Leasehold Improvements (renovation) / Acc. Depreciation | non_current_asset | |
| 2000 | Trade Payables | current_liability | `payables` |
| 2100 | Accrued Expenses | current_liability | `accrued` |
| 2110 | Accrued Salaries and Wages | current_liability | |
| 2200 / 2210 / 2220 | EPF / SOCSO / EIS Payable | current_liability | |
| 2300 | Customer Deposits | current_liability | catering pre-orders |
| 2400 | Short-term Loans | current_liability | cash flow: financing |
| 2500 | Bank Loan | non_current_liability | financing |
| 3000 | Capital | capital | `capital` |
| 3100 | Drawings | drawings | `drawings` |
| 3900 | Income Summary | income_summary | closing only |
| 4000 | Sales | sales | `sales` |
| 4010 | Sales Returns & Refunds | sales_contra | |
| 4020 | Sales Discounts | sales_contra | `sales_discount` |
| 4900 | Discount Received | other_income | |
| 4910 | Interest Income | other_income | |
| 4990 | Other Income | other_income | |
| 5000 | Cost of Sales | cost_of_sales | `cogs` |
| 6000 | Staff Salaries | operating_expense | |
| 6010 | Staff Wages (part-time) | operating_expense | |
| 6020 | Overtime | operating_expense | |
| 6030 | Employer EPF | operating_expense | |
| 6040 | Employer SOCSO & EIS | operating_expense | |
| 6100 | Rent Expense | operating_expense | |
| 6200 | Electricity | operating_expense | |
| 6210 | Water | operating_expense | |
| 6220 | Gas (cooking) | operating_expense | **not in your list, added for a kitchen; drop if unwanted** |
| 6230 | Internet & Telephone | operating_expense | |
| 6300 | Packaging (untracked) | operating_expense | |
| 6400 | Repairs & Maintenance | operating_expense | |
| 6410 | Cleaning | operating_expense | |
| 6500 | Advertising & Marketing | operating_expense | |
| 6600 | Merchant / Card Processing Fees | operating_expense | |
| 6610 | Bank Charges | operating_expense | |
| 6700 | Delivery Expense | operating_expense | |
| 6710 | Commission Expense (delivery platforms) | operating_expense | |
| 6800 | Licences & Permits | operating_expense | |
| 6810 | Insurance Expense | operating_expense | |
| 6900 | Depreciation Expense | operating_expense | |
| 6910 | Inventory Shrinkage & Wastage | operating_expense | `shrinkage` |
| 6920 | Discount Allowed | operating_expense | per D3 |
| 6930 | Bad Debts | operating_expense | |
| 6990 | Miscellaneous Expenses | operating_expense | |
| 8000 | Interest Expense | finance_cost | |

---

## 4. Statements in the study-guide formats

Computed in Dart from trial balances (as today), grouped by `subtype`:

- **Statement of Profit or Loss:** Sales → Less: sales returns & discounts → **Net revenue** → Less: Cost of
  sales → **Gross profit** → Other income → Less: Expenses (operating, then finance costs) → **Profit/(Loss)**.
  Plus period selector (day / month / year / custom).
- **Statement of Financial Position:** Non-current assets (each asset less its accumulated depreciation),
  Current assets (Inventory, Receivables, Cash and bank), **Total assets**; Equity (Capital + profit −
  drawings = closing equity), Non-current liabilities, Current liabilities, **Total equity and liabilities**.
- **Statement of Changes in Equity:** unchanged (already matches).
- **Statement of Cash Flows (new):** direct method from `cash_flow_statement` RPC; opening + net change =
  closing cash, checked against the TB cash balance.
- **General Journal:** add Folio column (account code). **Ledger:** add T-account view (Dr left / Cr right)
  as a toggle next to the running-balance view.
- PDF export updated for all of the above.

---

## 5. UI migration (non-accountant friendly)

### Navigation

| Tab (en / ms) | Who | Contents |
|---|---|---|
| **Home / Utama** | all | Today at a glance + quick actions |
| **Sell / Jual** | owner, manager, cashier | POS grid, today's sales list, void/refund |
| **Spend / Belanja** | owner, manager | Record expense, buy stock, expense history |
| **Stock / Stok** | owner, manager, inventory_staff | Items, low-stock alerts, stock take, waste, recipes |
| **More / Lagi** | all | Reports, Books (accountant tools), Products, Payment methods, Shop settings, Profile |

Tabs hidden by role. Desktop/tablet keeps the NavigationRail (existing `home_shell.dart`).

### Screens

1. **Onboarding (replaces company setup)**: plain questions, one per step:
   shop name → how customers pay (Cash / DuitNow QR / Card) → how much cash and bank money you start with →
   equipment you already own (optional) → done. Produces the opening entry via `setup_opening_balances`.
   Then a **getting-started checklist** on Home: add products, add ingredients, set recipes, record first sale.
2. **Home**: cards for Today's sales (vs yesterday ↑↓), Today's spending, Estimated profit (labelled
   "estimate", uses cost of sales, not cash spent, per brief §3.1 note), Cash in drawer, Low-stock count.
   Quick-action buttons: **Record sale · Record expense · Buy stock · Owner put in / took out**.
   7-day sales chart. Recent activity list in plain words ("Sale #0042 – RM 18.00 – DuitNow").
3. **Sell (POS)**: product grid by category with big buttons, cart, discount, payment method chips, split
   payment, amount tendered and change for cash. Receipt view. Void needs a reason.
4. **Record expense**: amount (big RM keypad) → category chips with icons → "Paid from" (Cash drawer / Bank /
   Not paid yet) → date, note, receipt photo. No account codes shown.
5. **Buy stock**: pick items, qty, total cost, supplier name, paid now or owe supplier. Shows new average cost.
6. **Stock**: list with level bars and red "low" badges; tap for movement history. Actions: Stock take
   (enter counted qty → system shows difference and value), Record waste (reason chips: expired, spoiled,
   dropped).
7. **Products & recipes**: product form with price and an "ingredients per burger" list; shows estimated
   cost per unit and margin.
8. **Reports** (plain titles with a one-line "what this tells you"):
   Sales report (by day / product / payment method / cashier), Best sellers, Expenses by category, Profit &
   Loss ("Is the shop making money?"), Cash flow ("Where did the cash go?"), Stock value & movements, Low
   stock. Each has PDF export.
9. **Books (accountant area)**: General journal (with Folio), Manual entry, Ledger (running / T-account),
   Trial balance, Worksheet, Statements, Year-end closing, Chart of accounts.
   - **Guided manual entries**: templates such as "Buy equipment", "Take a loan", "Repay loan", "Record
     depreciation", "Prepay rent" prefill the Dr/Cr lines; free-form entry remains.
   - **Chart of accounts**: grouped by friendly sections ("Money you have", "Things you own", "What you
     owe", "Owner's money", "Money coming in", "Costs"), each with the formal name underneath. "Add account"
     searches the template library.
10. **Everywhere**: "Accounting entry" expandable panel on every auto-posted record; ⓘ glossary tooltips on
    terms (Gross profit, Drawings, Accrued, Depreciation); empty states that say what to do next;
    confirmation snackbars in plain words ("Saved. RM 120.00 electricity paid from bank."); amounts always
    `RM 1,234.50`; Asia/Kuala_Lumpur dates; en and ms strings for everything.

### Dart structure (per pattern guide)

New features, each with model / services / repository / viewmodel / view:
`onboarding`, `pos` (sales), `expense`, `inventory` (items, recipes, stock movements, purchases), `product`,
`payment_method`, `cash_flow` (report), `audit`. Existing `account`, `journal`, `report` features are
updated for subtype, folio, T-account and the new statement layouts. Receipt upload via Supabase Storage in
the services layer.

---

## 6. Milestones

Each milestone: migration dry-run + scenario test in a rolled-back transaction, then apply; `flutter
analyze` + tests green; one commit.

| M | Scope | Done when |
|---|---|---|
| **M1** ✅ done 2026-11-30, applied | Migration A (subtypes, templates, starter chart, data backfill). Statements in guide format, Cash flow statement, Folio, T-account ledger. Chart of accounts grouped + template picker. | Statements match the study-guide layouts; TB still balances on existing data. |
| **M2** ✅ done 2026-11-30, `20261205000000_shop_setup.sql` applied | UI shell: new tabs, Home redesign, onboarding + opening balances, payment methods, owner put in/take out, plain-language strings, "Accounting entry" panel. Books area holds the old screens. | A non-accountant can set up a shop and see opening position without touching the journal. |
| **M3** ✅ done 2026-11-30, `20261206000000_expenses.sql` applied | Expenses: categories, record expense, accrued/not-paid, receipt upload, expense history & report. | Expense posts correct entry; appears in P&L by category. |
| **M4** ✅ done 2026-11-30, `20261207000000_sales.sql` applied | Products + POS: categories, products, sale, split payment, void/refund, sales reports. | Sale posts revenue entry; void reverses it. |
| **M5** ✅ done 2026-11-30, `20261208000000_inventory.sql` applied | Inventory: items, recipes, buy stock, weighted average, auto COGS on sale, waste, stock take, low-stock alerts, stock reports. | Gross profit uses recipe cost; buying stock does not hit P&L. |
| **M6** ✅ done 2026-11-30, `20261209000000_roles_and_audit.sql` applied | Roles (Migration C), audit log, dashboard read models, guided manual-entry templates, PDF for new reports. | Cashier sees only Sell; sensitive actions appear in audit log. |
| Later | Suppliers & purchase orders & AP aging; employees, shifts, attendance, payroll with EPF/SOCSO/EIS; company invites; AI assistant (read-only, cites records); multi-branch. | |

## 7. Tests

- Dart unit tests: sale totals, discount, split payment, change, weighted-average cost, COGS from recipe,
  statement grouping (gross profit, net revenue, current/non-current), cash flow classification.
- SQL scenario scripts (rolled back): each RPC's journal output balances and hits the right accounts; void
  reverses exactly; stock never changes without a movement row; RLS per role.

## 8. Risks / edge cases

- Negative stock from unrecorded purchases: allow, warn, fix by stock take.
- Recipe changes: cost snapshot on `sale_items` keeps history correct.
- Card settlement fees: payout lower than card sales; record fee via "Card payout" action
  (Dr Bank, Dr Merchant fees / Cr Card settlement receivable).
- Voids after year-end closing: blocked (closed year is locked).
- Rounding: all money in sen; average cost kept at 4 decimals, journal amounts rounded to sen with the
  remainder absorbed in the last line.

## Implementation notes

- M1: plain-language hints live in the existing `accounts.description` column (no `friendly_name`).
  Group names come from l10n (`accountSection*` plain, `accountSubtype*` formal).
- M1: statements are built once as `StatementSheet` rows (`lib/app/utils/statement_sheets.dart`) and drawn
  by both the page and the PDF.
- M1: verified in PGlite (scratch Postgres) — wipe past posted-entry guards, 67-account seed, 221 templates,
  cash flow reconciles to TB cash, T-account particulars, system-account guards, year-end closing.
- M2: tabs are Home · Reports · Books · More for now; Sell, Spend and Stock are added in M3–M5 and Reports/Books
  then move under More. Owner money is posted straight to the journal (`source_type = 'owner'`); no separate
  owner_transactions table. Home figures come from `period_activity()` (today, yesterday, month to date) and the
  trial balance's cash accounts.
- M3: 18 built-in expense categories (key → translated name via `expenseCategoryName`), owner/accountant can add
  their own (must post to an expense account). Unpaid = Cr Accrued Expenses; `pay_expense` clears it; `void_expense`
  posts opposite entries and keeps the record with a reason. Journal reversal refuses entries owned by a record
  (expense/sale/stock). Receipts: private `receipts` bucket, path `<company_id>/<timestamp>.<ext>`, read by members,
  upload by owner/accountant, no delete. Tabs: Home · Spend · Reports · Books · More; tabs build on first visit.
- M4: menu seeded from the brief (Beef 6, Chicken 5, Cheese 7, Fries 4; categories Burgers/Sides/Drinks/Add-ons
  with translated keys). `record_sale` prices from the DB, merges repeated products, payments must equal the total;
  posts Dr payment accounts + Dr Sales Discounts / Cr Sales (no COGS until M5). Void = opposite entry (mistake);
  refund = Dr Sales Returns and Refunds / Cr chosen cash account (full refunds only). Card payout clears Card
  Settlement (Dr Bank, Dr Merchant Fees). Split payment: first line takes the rest. No 5-sen cash rounding yet.
  Tabs: Home · Sell · Spend · Reports · More (Books, Menu, Payment methods, Expense categories under More).
- M5: weighted-average perpetual inventory. Seeded items (bun, beef/chicken patty, cheese, frozen fries kg, burger
  box, fries pack) and recipes for the sample menu. `record_sale` now also posts Dr Cost of Sales / Cr Inventory per
  inventory account from recipes (source `sale_cogs`) and snapshots `sale_items.unit_cost`; `void_sale` returns the
  stock at the cost it left at. Purchases Dr inventory / Cr cash or Trade Payables; `pay_supplier`; waste and stock
  count go to Inventory Shrinkage; starting stock per item posts Dr Inventory / Cr Capital (so onboarding no longer
  asks for a stock value). Stock may go negative (warned, fixed by a count). qty_on_hand/avg cost only change via
  RPCs. Tabs: Home · Sell · Spend · Stock · More (Reports under More). Home shows low-stock items.
- M6: roles owner / manager / accountant / cashier / inventory_staff / viewer; one permission matrix in
  `public.can(company, action)` (books, sell, undo_sale, expenses, pay, stock, menu, audit, members) used by every
  write RPC and write policy, mirrored by `MemberRole.can(Permission)` in Dart. Reads stay open to members; the app
  hides tabs/buttons by role (cashier: Sell · More; inventory staff: Stock · More; viewer: read-only). People join
  with an 8-character invite code (7 days, single use); staff of a shop not yet onboarded see a waiting screen.
  Audit log (triggers): sales voided/refunded, expenses cancelled/paid, price/product changes, waste/count/starting
  stock, journal reversals, year closing, membership and account changes, payment method changes. Guided entries
  in Books: buy equipment, take/repay loan (+interest), depreciation, prepay, use prepayment. PDF export for the
  sales and spending reports.
