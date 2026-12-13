import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/stat_tile.dart';
import '../../../core/ui/state_views.dart';
import '../application/dashboard_providers.dart';
import '../domain/period_figures.dart';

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
            const _SectionTitle('Today'),
            TileGrid(children: _periodTiles(s.today, 'Today\'s')),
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
            const SizedBox(height: 16),
            const Text(
              'Figures come from the posted ledger. Orders, best sellers, '
              'low stock, supplier payments and charts appear as Sales, '
              'Inventory and Suppliers are built.',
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
