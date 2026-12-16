import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/destinations.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/state_views.dart';
import '../application/dashboard_chart_providers.dart';

/// Monthly revenue, profit trend, expense breakdown and product mix
/// (PRD 4.1). Each chart has one series and one colour, so none needs a
/// legend; every value is in a tooltip or printed beside its bar.
class DashboardCharts extends ConsumerWidget {
  const DashboardCharts({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(dashboardChartsProvider).when(
          loading: () => const SizedBox(height: 120, child: LoadingView()),
          error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(dashboardChartsProvider)),
          data: (c) {
            final cards = [
              MonthlyBarsCard(
                key: const ValueKey('chart-revenue'),
                title: 'Monthly revenue',
                subtitle: 'Net revenue, last 6 months',
                bars: [for (final m in c.months) (month: m.month, value: m.revenue)],
              ),
              MonthlyBarsCard(
                key: const ValueKey('chart-profit'),
                title: 'Profit trend',
                subtitle: 'Net profit, last 6 months. Bars below the line are losses.',
                bars: [for (final m in c.months) (month: m.month, value: m.profit)],
              ),
              RankedBarsCard(
                key: const ValueKey('chart-expenses'),
                title: 'Expenses this month',
                subtitle: 'By account, from the ledger',
                bars: c.expenses,
                empty: 'No expenses this month yet.',
              ),
              RankedBarsCard(
                key: const ValueKey('chart-products'),
                title: 'Products this month',
                subtitle: 'Net sales by product',
                bars: c.products,
                empty: 'No sales this month yet.',
              ),
            ];
            return LayoutBuilder(builder: (context, box) {
              final columns = box.maxWidth >= 760 ? 2 : 1;
              final width = (box.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final card in cards) SizedBox(width: width, child: card),
              ]);
            });
          },
        );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: theme.textTheme.titleSmall),
          Text(subtitle,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          child,
        ]),
      ),
    );
  }
}

/// One bar per month around a zero line.
class MonthlyBarsCard extends StatelessWidget {
  const MonthlyBarsCard({super.key, required this.title, required this.subtitle, required this.bars});

  final String title;
  final String subtitle;
  final List<({DateTime month, Money value})> bars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final values = [for (final b in bars) b.value.value.toDouble()];
    final high = math.max(0.0, values.reduce(math.max));
    final low = math.min(0.0, values.reduce(math.min));
    final span = high - low;
    const plot = 140.0;
    double px(double v) => span == 0 ? 0 : v / span * plot;
    final above = span == 0 ? plot : px(high);
    final full = DateFormat('MMMM yyyy');

    return _ChartCard(
      title: title,
      subtitle: subtitle,
      child: Semantics(
        label: '$title: ${[for (final b in bars) '${full.format(b.month)} ${b.value.format()}'].join(', ')}',
        child: ExcludeSemantics(
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: Text('This month ${bars.last.value.format()}', style: theme.textTheme.labelMedium),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: plot + 1,
              child: Stack(children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: above,
                  child: Container(height: 1, color: theme.dividerColor),
                ),
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, v) in values.indexed)
                    Expanded(
                      child: Tooltip(
                        message: '${full.format(bars[i].month)}: ${bars[i].value.format()}',
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: 6,
                            right: 6,
                            top: v >= 0 ? above - px(v) : above + 1,
                            bottom: v >= 0 ? plot + 1 - above : math.max(0, plot - above - px(-v)),
                          ),
                          child: Center(
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 40),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary
                                    .withValues(alpha: i == values.length - 1 ? 1 : 0.55),
                                borderRadius: v >= 0
                                    ? const BorderRadius.vertical(top: Radius.circular(4))
                                    : const BorderRadius.vertical(bottom: Radius.circular(4)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ]),
            ),
            const SizedBox(height: 4),
            Row(children: [
              for (final b in bars)
                Expanded(
                  child: Text(DateFormat('MMM').format(b.month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Largest first, each with its amount and share of the total.
class RankedBarsCard extends StatelessWidget {
  const RankedBarsCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.bars,
    required this.empty,
  });

  final String title;
  final String subtitle;
  final List<({String label, Money value})> bars;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = bars.fold(Money.zero, (s, b) => s + b.value);
    final max = bars.fold(0.0, (m, b) => math.max(m, b.value.value.toDouble()));
    return _ChartCard(
      title: title,
      subtitle: subtitle,
      child: bars.isEmpty
          ? Text(empty)
          : Column(children: [
              for (final b in bars)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(b.label, overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 8),
                      Text('${b.value.format()} · ${safePercent(b.value, total, scale: 0) ?? 0}%',
                          style: theme.textTheme.labelMedium),
                    ]),
                    const SizedBox(height: 4),
                    FractionallySizedBox(
                      widthFactor: max <= 0 ? 0 : (b.value.value.toDouble() / max).clamp(0.0, 1.0),
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                        ),
                      ),
                    ),
                  ]),
                ),
            ]),
    );
  }
}

/// Shortcuts to the everyday tasks this role may do.
class QuickActions extends ConsumerWidget {
  const QuickActions({super.key});

  static const _actions = [
    ('New sale', Icons.point_of_sale, '/sales'),
    ('Record expense', Icons.receipt_long, '/expenses'),
    ('Update stock', Icons.inventory_2_outlined, '/inventory'),
    ('Order from supplier', Icons.local_shipping_outlined, '/suppliers'),
    ('Invoice customer', Icons.post_add, '/customers'),
    ('See reports', Icons.bar_chart, '/reports'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final granted = ref.watch(currentPermissionsProvider);
    final open = {for (final d in appDestinations) if (d.visibleWith(granted)) d.path};
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final (label, icon, path) in _actions)
        if (open.contains(path))
          ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: () => context.go(path)),
    ]);
  }
}
