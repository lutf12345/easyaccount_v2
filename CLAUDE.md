# upsi_accounting

Flutter app (Supabase backend, `provider` state management, gen-l10n en/ms).

## Toolchain

Use the fvm-pinned SDK: `.fvm/flutter_sdk/bin/flutter` (3.41.0). The `flutter` on PATH is 3.19.6
and cannot resolve `supabase_flutter`; its `gen-l10n` also empties `lib/l10n/gen/`.

- Analyze: `.fvm/flutter_sdk/bin/flutter analyze lib test`
- Test: `.fvm/flutter_sdk/bin/flutter test`
- Regenerate strings: `.fvm/flutter_sdk/bin/flutter gen-l10n`
- Run: `.fvm/flutter_sdk/bin/flutter run --dart-define-from-file=config/supabase.json`
  (git-ignored; copy `config/supabase.example.json`). VS Code's launch.json passes the same flag.
  Only the publishable key belongs there — never the service_role/secret key.
- Database: migrations in `supabase/migrations/`, applied in filename order.

## Architecture

Follow [docs/viewmodel_provider_pattern.md](docs/viewmodel_provider_pattern.md) for every feature:
View → ViewModel (`BaseViewModel`) → Repository → Services (`BaseServices`, the only Supabase layer),
results wrapped in `MyResponse`. The dashboard feature is the reference implementation.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- When graphify-out/graph.json exists, use the graph before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. For a precise structural lookup, run a terse `file:line` command — `graphify def NAME`, `graphify callers NAME` / `graphify callees NAME` (add `--depth 3` for callers of callers), `graphify chain FROM TO`, `graphify importers FILE`, `graphify tests NAME`, or `graphify outline FILE`; `callers` already cross-checks with rg, so do not grep again to confirm. Use `graphify query "<question>"` for a broad question about how a feature spans files. Read raw files only for the lines these commands point to. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. When the answer is under a Markdown heading, `graphify section "<heading>"` prints that section's text, so the .md need not be opened. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
