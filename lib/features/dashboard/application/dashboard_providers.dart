import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/application/ledger_providers.dart';
import '../../sales/domain/sale.dart';
import '../domain/period_figures.dart';

final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummary>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  final ledger = ref.watch(ledgerRepositoryProvider);
  final today = dateOnly(ref.watch(clockProvider)());
  final monthStart = DateTime(today.year, today.month, 1);

  final todayBalances = await ledger.balances(asOf: today, from: today);
  final monthBalances = await ledger.balances(asOf: today, from: monthStart);

  return DashboardSummary(
    today: PeriodFigures.fromBalances(todayBalances),
    monthToDate: PeriodFigures.fromBalances(monthBalances),
  );
});

/// Order counts, items sold, best seller and the 7-day sales trend.
class SalesActivity {
  const SalesActivity({
    required this.ordersToday,
    required this.itemsSoldToday,
    required this.bestSeller,
    required this.bestSellerQuantity,
    required this.trend,
  });

  /// Sales today that were not voided.
  final int ordersToday;

  /// Units sold today, less units refunded.
  final int itemsSoldToday;

  /// Most units sold over the last 7 days (null when nothing sold).
  final String? bestSeller;
  final int bestSellerQuantity;

  /// Net revenue per day from the ledger, oldest first, ending today.
  final List<({DateTime day, Money netRevenue})> trend;
}

final salesActivityProvider = FutureProvider.autoDispose<SalesActivity>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  final today = dateOnly(ref.watch(clockProvider)());
  final weekStart = today.subtract(const Duration(days: 6));
  final sales = [
    for (final s in await ref.watch(salesRepositoryProvider).list())
      if (s.status != SaleStatus.voided && !s.businessDate.isBefore(weekStart)) s,
  ];

  var orders = 0;
  var items = 0;
  final byProduct = <String, int>{};
  for (final s in sales) {
    final sold = s.lines.fold(0, (n, l) => n + l.remainingQuantity);
    if (dateOnly(s.businessDate) == today) {
      orders++;
      items += sold;
    }
    for (final l in s.lines) {
      byProduct[l.productName] = (byProduct[l.productName] ?? 0) + l.remainingQuantity;
    }
  }
  final best = byProduct.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));

  final ledger = ref.watch(ledgerRepositoryProvider);
  final trend = [
    for (var d = weekStart; !d.isAfter(today); d = d.add(const Duration(days: 1)))
      (day: d, netRevenue: PeriodFigures.fromBalances(await ledger.balances(asOf: d, from: d)).netRevenue),
  ];

  return SalesActivity(
    ordersToday: orders,
    itemsSoldToday: items,
    bestSeller: best.isEmpty ? null : best.first.key,
    bestSellerQuantity: best.isEmpty ? 0 : best.first.value,
    trend: trend,
  );
});
