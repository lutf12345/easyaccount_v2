# Phase 3 design: inventory, recipes, stock costing

Status: decided defaults, 13 Dec 2026. Scope comes from docs/PLAN.md Phase 3,
which the owner approved by asking to "commit and start phase 3". Open
question Q4 (negative stock) takes the plan's default: warn and allow.

## Intent

The kitchen's stock is tracked in grams, millilitres and pieces. Every sale
deducts its recipe's ingredients and posts their cost to Cost of Goods Sold
in the same journal entry as the sale. Stock coming in, counts, waste,
refunds and voids move stock and the books together, so the Inventory
accounts in the ledger always equal the stock valuation.

## Goals

1. Ingredients with a base unit (g, ml or pcs), an optional purchase unit
   (e.g. "box of 50", "kg" = 1000 g), minimum stock, reorder quantity,
   expiry tracking and an inventory account (1300 food, 1310 beverages,
   1320 packaging).
2. Opening stock, stock in (paid by cash, bank or on credit), stock count
   (adjust to counted quantity), and waste, each with a reason where it
   changes value without a purchase.
3. Recipes per product, versioned, with live theoretical cost and margin.
4. A sale deducts recipe quantities and posts COGS; a retried sale deducts
   once; a cart that is never paid deducts nothing.
5. A void returns every deducted ingredient at the cost it left at.
   A refund returns stock only for categories marked "restock on refund"
   (sealed drinks), at the original cost.
6. Expiry batches; low stock, out of stock and expiring-soon alerts; a
   low-stock card on the dashboard.
7. Movement history (insert-only) and a valuation that equals the GL.
8. Supabase SQL for all of the above (written, not run).

## Non-goals (later phases)

- Purchase orders, suppliers, goods receipts against POs (Phase 5).
- Branch transfers and per-branch stock (Phase 6).
- Product modifiers (extra cheese) and their recipe lines.
- Stored, resolvable alert records and push notifications: alerts are
  computed from current stock on every read.

## Anti-goals

- No stock figure or cost that is not derived from movements.
- No way to edit or delete a movement; corrections are new movements.
- No floating-point quantities or costs.

## Decided how

### Quantities and units

- Quantities are `Decimal` with up to 3 decimal places, always held in the
  ingredient's base unit (`g`, `ml`, `pcs`).
- Each ingredient may name a purchase unit with a factor to base (e.g.
  `kg` = 1000, `box (50)` = 50). Stock-in forms accept either unit and
  convert on entry.

### Costing: weighted average, kept exact in sen

Each ingredient keeps `quantity` and `value` (Money, whole sen). The average
cost is `value ÷ quantity` and is shown to 4 decimal places.

- Stock in: `quantity += q`, `value += cost paid`.
- Stock out (sale, waste, count loss) of `q`:
  - if `q` empties the stock exactly, the cost is the whole remaining value;
  - otherwise the cost is `round(q × value ÷ quantity)` to sen;
  - if stock is already zero or negative, the cost is `round(q × last
    average)` (last average is remembered from the last time stock was
    positive; zero if never stocked).
- Stock back in at a known cost (void, refund restock, count gain at
  average) adds that cost to value.

Because every movement's cost is in whole sen and the same amount is posted
to the ledger, the sum of all inventory values always equals the Inventory
account balances. A test checks this after a long random sequence.

### Negative stock (Q4)

Warn and allow. A sale that takes an ingredient below zero still
completes; the sale records which ingredients ran short, the receipt shows
it, and the ingredient shows as out of stock. Units sold short are costed at
the last average. When stock comes in while below zero, the shortfall is
settled at the incoming unit cost: what is left on hand is valued at that
cost and the difference goes to cost of goods sold, so value never has the
opposite sign to quantity. Waste cannot exceed what is on hand.

### Recipes

- A recipe belongs to a product; saving a change creates a new version and
  makes it active. Sale lines record the recipe version used and their
  unit cost, so history never changes.
- A recipe line is an ingredient and a quantity in base units, plus an
  optional waste percentage: quantity used = qty × (1 + waste% ÷ 100).
- Theoretical cost = Σ quantity used × current average cost, rounded to
  sen. Margin = (selling price − cost) ÷ selling price.
- Only products with an active recipe deduct stock. `trackInventory` is
  set automatically when a recipe exists.

### Posting

| Event | Debit | Credit |
|---|---|---|
| Opening stock | inventory account | 3900 Opening Balance Equity |
| Stock in | inventory account | 1000 cash, 1100 bank, or 2000 payable |
| Sale (added to the sale entry) | COGS per inventory account: 1300→5000, 1310→5010, 1320→5020 | inventory account |
| Void (mirror of the whole sale entry) | inventory | COGS |
| Refund with restock (added to the refund entry) | inventory | COGS |
| Count loss | 5110 Inventory Shrinkage | inventory |
| Count gain | inventory | 5110 |
| Waste | 5100 Inventory Waste and Spoilage | inventory |

### Movements

Types: `opening`, `stock_in`, `sale`, `void_return`, `refund_return`,
`count`, `waste`. Each has quantity (signed), cost (signed Money), source
and journal entry. Insert-only.

### Batches and alerts

- Ingredients that track expiry need an expiry date on stock in; each stock
  in or opening creates a batch. Stock out takes from the batch that
  expires first. Batches are for expiry only; cost stays weighted average.
- Alerts, computed on read:
  - out of stock: quantity ≤ 0;
  - low stock: 0 < quantity ≤ minimum;
  - expiring: a batch with stock left expiring within 3 days (or expired).

### Authorisation

- Ingredients and stock movements need `inventory.manage` (owner,
  manager). Recipes need `products.manage`. Cashiers do neither; their
  sales deduct stock automatically.
- Count or waste worth more than RM 200 is flagged as an unusual movement
  in the audit log.

### Restock policy

`restockOnRefund` per product category, off by default; the demo marks
Beverages on (canned drinks). The flag is copied onto each sale line when
sold, so changing the category later does not change refunds of earlier
sales.

## Left to the builder

Widget layout, message wording, demo ingredients and recipes (realistic
Malaysian supplier prices; the classic burger must use 1 patty, 1 bun,
1 cheese slice, 20 g lettuce, 15 g sauce so the plan's "done when" check
holds).
