# Prompt: Build the demo documentation for eazy-accounting-v2

> Copy everything below the line into Claude (Claude Code, opened in this project folder).
> It produces `docs/DEMO_GUIDE.md`, the document you hand to / present to your lecturer.

---

You are helping me prepare a **lecturer demo** for my coursework project **eazy-accounting-v2**
(Flutter package name `upsi_accounting`, branded in the app as **BurgerBoss**). Read the project
before writing anything. Start with these files, then open any others you need:

- `CLAUDE.md` (toolchain, how to run, architecture rule)
- `docs/burgerboss_plan.md` (goals, decisions D1–D7, milestones, database design)
- `docs/viewmodel_provider_pattern.md` (View → ViewModel → Repository → Services pattern)
- `supabase/migrations/*.sql` in filename order (schema, RPCs, RLS, roles, audit log)
- `lib/app/view/home/home_shell.dart` and `lib/app/view/home/more_page.dart` (navigation and role-based tabs)
- `lib/app/view/**` and `lib/app/viewmodel/**` (every screen I can show)
- `test/**` and `supabase/tests/**` (evidence that it works)

Only describe features that actually exist in the code. If the plan mentions something that is not
implemented (e.g. suppliers/PO, payroll, AI assistant), list it under "Future work", never as done.
If something is unclear, write `TODO(me): ...` instead of guessing.

## What to produce

Create **`docs/DEMO_GUIDE.md`** with these sections, in this order:

1. **Project overview** (half a page)
   - Problem: a burger-shop owner who is not an accountant still needs a complete double-entry
     accounting cycle.
   - Solution in one paragraph: everyday screens (Sell, Spend, Stock) speak plain language and
     post journal entries automatically; accountant tools sit behind "Books".
   - Tech stack table: Flutter (fvm 3.41.0), Supabase (Postgres, Auth, Storage, RLS, RPCs),
     `provider`, gen-l10n (English / Bahasa Melayu), `pdf` + `printing` for PDF export.
   - Target platforms that the repo actually builds for (check `android/`, `ios/`, `web/`,
     `windows/`, `.github/workflows/`).

2. **Architecture**
   - A Mermaid diagram of View → ViewModel (`BaseViewModel`) → Repository → Services
     (`BaseServices`) → Supabase, with results wrapped in `MyResponse`.
   - A Mermaid diagram of the main database tables and how operational records
     (sales, expenses, stock purchases, owner transactions) link to `journal_entries` /
     `journal_lines`.
   - Explain the key design rule: **the journal is the single source of truth**; ledger, trial
     balance and statements are derived, never stored.

3. **Accounting concepts demonstrated** (this is what the lecturer will grade most)
   A table mapping each concept to the screen and the file that implements it, for example:
   chart of accounts & account subtypes, double entry (Dr = Cr enforced), general journal,
   general ledger, trial balance, worksheet, income statement / SOFP / SOCE / cash flow,
   year-end closing (Income Summary, Capital, Drawings), perpetual inventory with
   weighted-average cost, sales discounts as contra-revenue, accrued expenses.
   For each automatic transaction (sale, expense, stock purchase, stock waste, owner capital in /
   drawing), show the exact **Dr / Cr entry** it posts, taken from the SQL RPCs.

4. **Demo script** (the core of the document, about 10–15 minutes)
   A numbered, step-by-step walkthrough I can follow live. For each step give:
   *What I click → What appears → What I say (1–2 sentences) → Accounting point being proved.*
   Suggested flow (adjust to what the code really supports):
   1. Register / log in, set up the shop (company setup + onboarding, payment methods).
   2. Owner puts in capital (Owner money).
   3. Buy stock (Buy stock page) → show inventory increases and the Dr Inventory entry.
   4. Set up menu products and recipes (Menu, Recipe).
   5. Sell a few burgers at the POS with a discount and split payment → open the
      "Accounting entry" panel to show sales + cost-of-sales entries.
   6. Record an expense (e.g. electricity, one paid, one "not paid yet").
   7. Stock count with a wastage difference → shrinkage entry.
   8. Open Books: journal, ledger, trial balance (balanced), worksheet.
   9. Financial statements → export PDF.
   10. Year-end closing.
   11. Roles: invite a cashier, show they only see Sell + More; show the audit log.
   12. Switch language to Bahasa Melayu.
   Include **sample demo data** (shop name, product prices in RM, stock quantities and costs)
   so that the numbers are consistent across all steps, and give the **expected trial balance
   totals** and **expected net profit** at the end so I can check the app live.

5. **Testing & quality evidence**
   - List the Flutter test files by area (model / view / viewmodel) and what each covers.
   - List the SQL tests under `supabase/tests/` and what they prove (permissions / RLS).
   - Give the exact commands: `.fvm/flutter_sdk/bin/flutter analyze lib test` and
     `.fvm/flutter_sdk/bin/flutter test`. If you can run them, run them and paste the summary
     (number passed/failed); otherwise mark it `TODO(me): paste result`.

6. **How to run the project** (for the lecturer)
   Prerequisites, copying `config/supabase.example.json` to `config/supabase.json`
   (publishable key only — never the service_role key), applying migrations in order,
   and the `flutter run --dart-define-from-file=config/supabase.json` command.

7. **Screenshot checklist**
   A table of every screenshot I should capture for the report: step number, screen name,
   what must be visible in it, suggested file name (e.g. `docs/screenshots/05_pos_sale.png`).

8. **Likely lecturer questions & answers**
   8–12 questions a lecturer might ask (e.g. "Why perpetual and not periodic inventory?",
   "How do you stop an unbalanced entry?", "How is data secured between shops?",
   "What happens when a sale is voided?") with short answers backed by the code.

9. **Limitations & future work**
   Honest list taken from the plan's open items and anything not implemented.

## Style rules

- Write for a lecturer: clear, formal but simple English, short paragraphs, tables where useful.
- Every claim about a feature must point to a file path (e.g. `lib/app/view/sales/sell_page.dart`).
- Money in RM with 2 decimals. Use Dr / Cr notation consistently.
- Don't change any source code. Only create `docs/DEMO_GUIDE.md` (and `docs/screenshots/` if needed).
- When done, give me a 5-line summary and a list of every `TODO(me)` I still need to fill in.
