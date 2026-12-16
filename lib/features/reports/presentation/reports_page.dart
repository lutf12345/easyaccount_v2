import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/clock.dart';
import '../../../core/ui/state_views.dart';
import '../application/report_export.dart';
import '../application/report_providers.dart';
import '../domain/books_health.dart';
import '../domain/report_kind.dart';
import '../domain/report_table.dart';

/// Quick date ranges, worked out from today.
enum ReportPreset {
  today('Today'),
  last7('Last 7 days'),
  thisMonth('This month'),
  lastMonth('Last month'),
  thisYear('This year'),
  custom('Choose dates…');

  const ReportPreset(this.label);

  final String label;

  DateTimeRange range(DateTime now) {
    final t = dateOnly(now);
    return switch (this) {
      today => DateTimeRange(start: t, end: t),
      last7 => DateTimeRange(start: DateTime(t.year, t.month, t.day - 6), end: t),
      lastMonth => DateTimeRange(start: DateTime(t.year, t.month - 1), end: DateTime(t.year, t.month, 0)),
      thisYear => DateTimeRange(start: DateTime(t.year), end: t),
      thisMonth || custom => DateTimeRange(start: DateTime(t.year, t.month), end: t),
    };
  }
}

/// Every report with a date range, CSV, PDF and print, plus the books
/// health page (docs/PLAN.md section 8).
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  /// Null means the books health page.
  ReportKind? _kind = ReportKind.salesDaily;
  late DateTimeRange _range = ReportPreset.thisMonth.range(ref.read(clockProvider)());

  @override
  Widget build(BuildContext context) {
    final granted = ref.watch(currentPermissionsProvider);
    final kinds = [for (final k in ReportKind.values) if (granted.contains(k.permission)) k];
    final health = granted.contains(Permission.reportsFinancial);
    if (kinds.isEmpty) return const EmptyView(title: 'No reports available');
    final kind = _kind == null ? (health ? null : kinds.first) : (kinds.contains(_kind) ? _kind : kinds.first);

    final body = kind == null
        ? const _HealthView()
        : _ReportView(kind: kind, range: _range, onRange: (r) => setState(() => _range = r));

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 900) {
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 270, child: _menu(kinds, health, kind)),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: DropdownButtonFormField<ReportKind?>(
            key: const ValueKey('report-picker'),
            isExpanded: true,
            initialValue: kind,
            decoration: const InputDecoration(labelText: 'Report'),
            items: [
              for (final k in kinds) DropdownMenuItem(value: k, child: Text(k.label)),
              if (health) const DropdownMenuItem(value: null, child: Text('Books health')),
            ],
            onChanged: (k) => setState(() => _kind = k),
          ),
        ),
        Expanded(child: body),
      ]);
    });
  }

  Widget _menu(List<ReportKind> kinds, bool health, ReportKind? selected) => Material(
        type: MaterialType.transparency,
        child: ListView(
          key: const ValueKey('report-menu'),
          padding: const EdgeInsets.only(top: 8, bottom: 72), // clear of messages
          children: [
            for (final g in ReportGroup.values)
              if (kinds.any((k) => k.group == g)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(g.label, style: Theme.of(context).textTheme.labelLarge),
                ),
                for (final k in kinds)
                  if (k.group == g)
                    ListTile(
                      dense: true,
                      title: Text(k.label),
                      selected: k == selected,
                      onTap: () => setState(() => _kind = k),
                    ),
              ],
            if (health)
              ListTile(
                dense: true,
                title: const Text('Books health'),
                selected: selected == null,
                onTap: () => setState(() => _kind = null),
              ),
          ],
        ),
      );
}

class _ReportView extends ConsumerWidget {
  const _ReportView({required this.kind, required this.range, required this.onRange});

  final ReportKind kind;
  final DateTimeRange range;
  final ValueChanged<DateTimeRange> onRange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reportProvider((kind: kind, range: range)));
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(kind.label, style: text.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          PopupMenuButton<ReportPreset>(
            key: const ValueKey('report-range'),
            tooltip: 'Change dates',
            onSelected: (p) => _pick(context, ref, p),
            itemBuilder: (_) => [
              for (final p in ReportPreset.values) PopupMenuItem(value: p, child: Text(p.label)),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).colorScheme.outline),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.date_range, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(kind.asAt
                  ? 'As at ${reportDate.format(range.end)}'
                  : '${reportDate.format(range.start)} – ${reportDate.format(range.end)}'),
                ),
                const Icon(Icons.arrow_drop_down, size: 18),
              ]),
            ),
          ),
          for (final (label, icon, action) in [
            ('CSV', Icons.table_view_outlined, _csv),
            ('PDF', Icons.picture_as_pdf_outlined, _pdf),
            ('Print', Icons.print_outlined, _print),
          ])
            OutlinedButton.icon(
              icon: Icon(icon, size: 18),
              label: Text(label),
              onPressed: switch (report) {
                AsyncData(:final value) => () => _run(context, () => action(ref, value)),
                _ => null,
              },
            ),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: report.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(reportDataProvider)),
            data: (t) => ReportTableView(table: t),
          ),
        ),
      ]),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref, ReportPreset preset) async {
    if (preset != ReportPreset.custom) return onRange(preset.range(ref.read(clockProvider)()));
    final r = await showDateRangePicker(
        context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDateRange: range);
    if (r != null) onRange(r);
  }

  /// Runs an export and says what happened; null means the user cancelled.
  static Future<void> _run(BuildContext context, Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      message = await action();
    } catch (e) {
      message = 'That did not work: $e';
    }
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  static String _business(WidgetRef ref) => ref.read(sessionProvider)!.business.name;

  static Future<String?> _csv(WidgetRef ref, ReportTable t) async {
    final name = reportFileName(t, 'csv');
    final bytes = csvBytes(reportToCsv(t, businessName: _business(ref)));
    return await ref.read(reportOutputProvider).save(name, 'text/csv', bytes) ? 'Saved $name.' : null;
  }

  static Future<String?> _pdf(WidgetRef ref, ReportTable t) async {
    final output = ref.read(reportOutputProvider);
    final name = reportFileName(t, 'pdf');
    final bytes = await reportToPdf(t, businessName: _business(ref), printedAt: ref.read(clockProvider)());
    return await output.save(name, 'application/pdf', bytes) ? 'Saved $name.' : null;
  }

  static Future<String?> _print(WidgetRef ref, ReportTable t) async {
    final output = ref.read(reportOutputProvider);
    final bytes = await reportToPdf(t, businessName: _business(ref), printedAt: ref.read(clockProvider)());
    await output.printPdf(t.title, bytes);
    return null;
  }
}

/// A report on screen. Rows are built as they scroll into view, so a long
/// ledger stays quick; wide reports scroll sideways.
class ReportTableView extends StatelessWidget {
  const ReportTableView({super.key, required this.table});

  final ReportTable table;

  @override
  Widget build(BuildContext context) {
    if (table.isEmpty) {
      return const EmptyView(title: 'Nothing to report', message: 'There are no records for these dates.');
    }
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final widths = [
      for (final (i, c) in table.columns.indexed)
        24 +
            8.6 * scale *
                [
                  c.label.length,
                  for (final r in table.rows)
                    if (r.style != ReportRowStyle.heading || c.numeric)
                      math.min(formatCell(r.cells[i], style: r.style).length, 38),
                ].reduce(math.max),
    ];

    Widget cells(List<String> texts, TextStyle? style) => Row(children: [
          for (final (i, s) in texts.indexed)
            SizedBox(
              width: widths[i],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  s,
                  style: table.columns[i].numeric
                      ? style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])
                      : style,
                  textAlign: table.columns[i].numeric ? TextAlign.right : TextAlign.left,
                ),
              ),
            ),
        ]);

    final body = theme.textTheme.bodyMedium;
    final strong = body?.copyWith(fontWeight: FontWeight.w700);
    final divider = BorderSide(color: theme.dividerColor);

    return LayoutBuilder(builder: (context, box) {
      final natural = widths.reduce((a, b) => a + b);
      // Give spare room to the first text column.
      final spare = math.min(box.maxWidth, 1000.0) - natural;
      if (spare > 0) widths[table.columns.indexWhere((c) => !c.numeric)] += spare;
      return Scrollbar(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          primary: true,
          child: SizedBox(
            width: math.max(natural, widths.reduce((a, b) => a + b)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DecoratedBox(
                decoration: BoxDecoration(border: Border(bottom: divider)),
                child: cells([for (final c in table.columns) c.label], strong),
              ),
              Expanded(
                child: ListView.builder(
                  primary: false,
                  itemCount: table.rows.length + 1,
                  itemBuilder: (context, i) {
                    if (i == table.rows.length) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
                        child: Text(table.notes.join('\n'), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                      );
                    }
                    final r = table.rows[i];
                    final row = cells([for (final c in r.cells) formatCell(c, style: r.style)],
                        r.style == ReportRowStyle.normal ? body : strong);
                    return r.style == ReportRowStyle.total
                        ? DecoratedBox(decoration: BoxDecoration(border: Border(top: divider)), child: row)
                        : row;
                  },
                ),
              ),
            ]),
          ),
        ),
      );
    });
  }
}

/// The reconciliations, each with both figures and any difference.
class _HealthView extends ConsumerWidget {
  const _HealthView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return ref.watch(booksHealthProvider).when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(reportDataProvider)),
          data: (checks) {
            final failed = checks.where((c) => !c.passed).length;
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text('Books health', style: text.titleLarge),
              const SizedBox(height: 4),
              Text(failed == 0
                  ? 'All ${checks.length} checks pass on everything posted so far.'
                  : '$failed of ${checks.length} checks found a difference.'),
              const SizedBox(height: 12),
              for (final c in checks) _HealthCard(check: c),
            ]);
          },
        );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.check});

  final HealthCheck check;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget line(String label, String value, {Color? color}) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 12),
            Text(value, style: theme.textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ]),
        );
    final error = theme.colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(check.passed ? Icons.check_circle_outline : Icons.error_outline,
                color: check.passed ? theme.colorScheme.primary : error),
            const SizedBox(width: 8),
            Expanded(child: Text(check.title, style: theme.textTheme.titleSmall)),
            Text(check.passed ? 'Agrees' : 'Difference'),
          ]),
          line(check.leftLabel, check.left.format()),
          line(check.rightLabel, check.right.format()),
          if (check.manual case final m? when !m.isZero) line('Manual entries and opening balances', m.format()),
          if (!check.passed) line('Unexplained difference', check.difference.format(), color: error),
        ]),
      ),
    );
  }
}
