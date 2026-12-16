import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../reports/application/report_providers.dart';
import '../../reports/domain/report_builder.dart';
import '../../reports/domain/report_kind.dart';
import '../../reports/domain/report_table.dart';

typedef ChartBar = ({String label, Money value});

class DashboardChartData {
  const DashboardChartData({required this.months, required this.expenses, required this.products});

  /// The last six months, oldest first, ending with this month to date.
  final List<({DateTime month, Money revenue, Money profit})> months;
  final List<ChartBar> expenses;
  final List<ChartBar> products;
}

/// Keeps the [keep] largest and adds the rest up as "Other".
List<ChartBar> topWithOther(List<ChartBar> bars, {int keep = 5}) {
  final sorted = [for (final b in bars) if (b.value > Money.zero) b]
    ..sort((a, b) => b.value.compareTo(a.value));
  if (sorted.length <= keep + 1) return sorted;
  return [
    ...sorted.take(keep),
    (label: 'Other (${sorted.length - keep})', value: sumMoney(sorted.skip(keep).map((b) => b.value))),
  ];
}

/// Chart figures, from the same statements and reports the user can open.
final dashboardChartsProvider = FutureProvider.autoDispose<DashboardChartData>((ref) async {
  final data = await ref.watch(reportDataProvider.future);
  final today = dateOnly(ref.watch(clockProvider)());
  final monthStart = DateTime(today.year, today.month);
  final products = buildReport(ReportKind.productPerformance, data, from: monthStart, to: today);
  return DashboardChartData(
    months: [
      for (var back = 5; back >= 0; back--)
        () {
          final month = DateTime(today.year, today.month - back);
          final end = back == 0 ? today : DateTime(today.year, today.month - back + 1, 0);
          final p = data.books.profitAndLoss(from: month, to: end);
          return (month: month, revenue: p.netRevenue, profit: p.profit);
        }(),
    ],
    expenses: topWithOther([
      for (final l in data.books.profitAndLoss(from: monthStart, to: today).expenses.lines)
        (label: l.label, value: l.amount),
    ]),
    products: topWithOther([
      for (final r in products.rows)
        if (r.style == ReportRowStyle.normal) (label: r.cells[1]! as String, value: r.cells[3]! as Money),
    ]),
  );
});
