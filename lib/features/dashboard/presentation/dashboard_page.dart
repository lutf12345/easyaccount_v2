import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/stat_tile.dart';
import '../../../core/ui/state_views.dart';
import '../../inventory/application/inventory_providers.dart';
import '../../inventory/presentation/inventory_page.dart';
import '../application/dashboard_providers.dart';
import '../domain/period_figures.dart';
import 'dashboard_charts.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    return summary.when(
      loading: () => const LoadingView(message: 'Loading figures…'),
      error: (e, _) => ErrorView(
        message: '$e',
        onRetry: () => ref.invalidate(dashboardSummaryProvider),
      ),
      data: (s) => RefreshIndicator(
        onRefresh: () => ref.refresh(dashboardSummaryProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const QuickActions(),
            const SizedBox(height: 16),
            const _SectionTitle('Today'),
            TileGrid(children: _periodTiles(s.today, 'Today\'s')),
            const SizedBox(height: 12),
            const _SalesActivitySection(),
            const _StockAlertsCard(),
            const SizedBox(height: 24),
            const _SectionTitle('This month'),
            TileGrid(children: [
              StatTile(
                label: 'Monthly revenue',
                value: s.monthToDate.netRevenue.format(),
                icon: Icons.trending_up,
              ),
              StatTile(
                label: 'Monthly expenses',
                value: s.monthToDate.expenses.format(),
                icon: Icons.receipt_long,
              ),
              StatTile(
                label: 'Net profit (month)',
                value: s.monthToDate.netProfit.format(),
                icon: Icons.account_balance_wallet,
                valueColor: _profitColor(s.monthToDate.netProfit),
              ),
              StatTile(
                label: 'Profit margin',
                value: _percent(s.monthToDate.profitMarginPercent),
                icon: Icons.percent,
                caption: 'Net profit ÷ revenue',
              ),
              StatTile(
                label: 'Food cost',
                value: _percent(s.monthToDate.foodCostPercent),
                icon: Icons.lunch_dining,
                caption: 'Food COGS ÷ food sales',
              ),
            ]),
            const SizedBox(height: 12),
            const DashboardCharts(),
            const SizedBox(height: 16),
            const Text(
              'Money figures come from the posted ledger.',
              style: TextStyle(color: BBColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _periodTiles(PeriodFigures f, String prefix) => [
        StatTile(
          label: '$prefix sales',
          value: f.netRevenue.format(),
          icon: Icons.point_of_sale,
        ),
        StatTile(
          label: '$prefix expenses',
          value: f.expenses.format(),
          icon: Icons.receipt_long,
        ),
        StatTile(
          label: 'Gross profit',
          value: f.grossProfit.format(),
          icon: Icons.show_chart,
          caption: 'Sales − cost of goods sold',
          valueColor: _profitColor(f.grossProfit),
        ),
        StatTile(
          label: 'Net profit',
          value: f.netProfit.format(),
          icon: Icons.account_balance_wallet,
          caption: 'Gross profit − expenses',
          valueColor: _profitColor(f.netProfit),
        ),
      ];

  static Color? _profitColor(Money m) => m.isNegative ? BBColors.error : null;

  static String _percent(Decimal? p) => p == null ? '—' : '${p.toStringAsFixed(1)}%';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

/// Orders, items sold, best seller and the 7-day sales trend.
class _SalesActivitySection extends ConsumerWidget {
  const _SalesActivitySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(salesActivityProvider);
    return activity.when(
      loading: () => const SizedBox(height: 120, child: LoadingView()),
      error: (e, _) => ErrorView(message: '$e'),
      data: (a) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TileGrid(children: [
          StatTile(
            label: "Today's orders",
            value: '${a.ordersToday}',
            icon: Icons.receipt,
          ),
          StatTile(
            label: 'Items sold today',
            value: '${a.itemsSoldToday}',
            icon: Icons.lunch_dining,
            caption: 'Less refunded items',
          ),
          StatTile(
            label: 'Best seller (7 days)',
            value: a.bestSeller ?? '—',
            icon: Icons.star_outline,
            caption: a.bestSeller == null ? 'No sales yet' : '${a.bestSellerQuantity} sold',
          ),
        ]),
        const SizedBox(height: 12),
        _TrendCard(trend: a.trend),
      ]),
    );
  }
}

/// Single-series bar chart of daily net sales. One brand hue, no legend,
/// a tooltip on each bar and the value printed only for today.
class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.trend});

  final List<({DateTime day, Money netRevenue})> trend;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final max = trend.fold<double>(
        0, (m, t) => t.netRevenue.value.toDouble() > m ? t.netRevenue.value.toDouble() : m);
    final weekday = DateFormat('EEE');
    final dayLabel = DateFormat('EEE d MMM');
    const plotHeight = 140.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sales, last 7 days', style: text.titleSmall),
          Text('Net sales per day, from the ledger',
              style: text.bodySmall?.copyWith(color: BBColors.muted)),
          const SizedBox(height: 16),
          Semantics(
            label: 'Net sales per day: ${[
              for (final t in trend) '${dayLabel.format(t.day)} ${t.netRevenue.format()}'
            ].join(', ')}',
            child: ExcludeSemantics(
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < trend.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(children: [
                        SizedBox(
                          height: 18,
                          child: i == trend.length - 1
                              ? Text(trend[i].netRevenue.format(),
                                  style: text.labelSmall, overflow: TextOverflow.visible, softWrap: false)
                              : null,
                        ),
                        Tooltip(
                          message: '${dayLabel.format(trend[i].day)}: ${trend[i].netRevenue.format()}',
                          child: Container(
                            key: ValueKey('trend-bar-$i'),
                            height: plotHeight,
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: max <= 0
                                  ? 0
                                  : (trend[i].netRevenue.value.toDouble().clamp(0, max) / max) *
                                      plotHeight,
                              constraints: const BoxConstraints(maxWidth: 40),
                              decoration: BoxDecoration(
                                color: i == trend.length - 1
                                    ? BBColors.orange
                                    : BBColors.orange.withValues(alpha: 0.55),
                                borderRadius:
                                    const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                          ),
                        ),
                        Container(height: 1, color: BBColors.border),
                        const SizedBox(height: 4),
                        Text(weekday.format(trend[i].day),
                            style: text.labelSmall?.copyWith(color: BBColors.muted)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Low stock, out of stock and expiring batches (PRD 4.1, 4.4).
class _StockAlertsCard extends ConsumerWidget {
  const _StockAlertsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(currentPermissionsProvider).contains(Permission.inventoryManage)) {
      return const SizedBox.shrink();
    }
    final alerts = ref.watch(stockAlertsProvider).value;
    if (alerts == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('Stock alerts', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(width: 8),
              if (alerts.isNotEmpty)
                Text('${alerts.length}', style: const TextStyle(color: BBColors.muted)),
              const Spacer(),
              TextButton(
                onPressed: () => context.go('/inventory'),
                child: const Text('Open inventory'),
              ),
            ]),
            if (alerts.isEmpty)
              const Text('Nothing is low, out or about to expire.',
                  style: TextStyle(color: BBColors.muted)),
            for (final a in alerts.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(alertIcon(a.type), size: 18, color: alertColor(a.type)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(a.message)),
                ]),
              ),
            if (alerts.length > 6)
              Text('and ${alerts.length - 6} more', style: const TextStyle(color: BBColors.muted)),
          ]),
        ),
      ),
    );
  }
}
