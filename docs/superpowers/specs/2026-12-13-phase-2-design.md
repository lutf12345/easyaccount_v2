# Phase 2 design: products, POS, sales, expenses

Status: decided defaults, 13 Dec 2026. Scope comes from docs/PLAN.md Phase 2,
which the owner approved by asking to "execute phase 2".

## Intent

A cashier can ring up a burger order and take payment; a manager can void or
refund it with authorisation; managers record expenses that the owner
approves. Every money movement posts a balanced journal entry through the
Phase 1 ledger, and the dashboard shows orders and best sellers from real
sales.

## Goals

1. Menu: categories and products with prices, SKU, availability.
2. POS: pick products, quantities, order discount, SST (if enabled), one
   payment method, 5 sen cash rounding, change due, receipt view.
3. Sales history: search, date filter; cashiers see only their own.
4. Void (same day) and refund (by item and quantity) with approval.
5. Expenses: record, categorise, approve or reject, post, reverse.
6. Dashboard: orders today, items sold, best seller, 7-day sales trend.
7. Supabase SQL for all of the above (written, not run).

## Non-goals (later phases)

- Inventory deduction and COGS posting (Phase 3).
- Product images and expense receipt uploads (need Supabase Storage).
- Split payments, customer accounts, held/open orders, printing to a
  receipt printer.

## Anti-goals

- No figure shown that is not computed from stored records.
- No way to change a completed sale or a posted expense other than
  void, refund or reversal.

## Constraints

- Runs on in-memory repositories in demo mode (no database yet, owner's
  database decision is pending). SQL migrations are written for the
  Supabase expert but not executed.
- Money in `Money`/`Decimal`, rounded half-up to sen only where stated.
- One `LedgerRepository.post` call per business event, with the event's
  idempotency key, so retries never double-post.

## Approaches considered

1. **Services over repositories (picked).** A `SalesService` and
   `ExpenseService` validate, calculate and post to the ledger, then store
   the record. Mirrors the SQL RPCs one-to-one, so the Supabase swap
   replaces the service body with an RPC call.
2. Logic in Riverpod controllers. Rejected: mixes UI state with posting
   rules and is hard to test without widgets.
3. Event-sourced sales. Rejected: more machinery than a small restaurant
   needs.

## Decided how

### Calculation (pure Dart, `features/sales/domain/sale_calculator.dart`)

- Line gross = unit price × qty.
- Order discount: fixed RM or percent of subtotal, capped at subtotal,
  allocated to lines in proportion to gross by largest remainder so line
  discounts sum exactly.
- Tax off by default. When on:
  - exclusive: tax = round((subtotal − discount) × rate ÷ 100);
  - inclusive: tax = round((subtotal − discount) × rate ÷ (100 + rate)).
  Tax is allocated to lines the same way.
- Total = subtotal − discount + (exclusive tax). Cash payments round the
  total to 5 sen; the difference is the rounding adjustment.
- Line revenue (credited to its category's revenue account) = gross, minus
  line tax when prices include tax.

### Posting

| Event | Debit | Credit |
|---|---|---|
| Sale | payment account (amount paid); 4800 discount; 7200 if rounded down | revenue per category (4000/4100/4200); 2200 SST; 7200 if rounded up |
| Void | exact mirror of the sale entry | |
| Refund | 4900 returns (net revenue part); 2200 SST part; 7200 if rounded up | payment account; 7200 if rounded down |
| Expense approved | category's expense account | 1000 cash, 1100 bank, or 2000 payable (unpaid) |
| Expense reversed | mirror of the expense entry | |

Payment accounts: cash 1000, card 1110, DuitNow QR 1120, online transfer
1100, other 1100.

### Authorisation

- Void needs `sales.void`; refund needs `sales.refund`. A user without it
  (a cashier) can still do it if a manager or owner enters their approval
  PIN on the device. Demo PINs: owner 1111, manager 2222 (stored as
  SHA-256 hashes; the database version uses `approval_pin_hash`).
- Void only on the sale's business date and only if not refunded.
- Expenses: creating needs `expenses.create`; approving needs
  `expenses.approve`. A creator who can approve may save and approve in one
  step. Rejection needs a reason.

### Numbering

Sales `S-000001`, refunds `R-000001`, expenses `E-000001`, per business.

## Left to the builder

Widget layout details, wording of messages, and the demo menu's exact
items and prices (must be realistic RM prices).
