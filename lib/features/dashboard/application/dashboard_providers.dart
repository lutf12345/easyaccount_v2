import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../accounting/application/ledger_providers.dart';
import '../domain/period_figures.dart';

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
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
