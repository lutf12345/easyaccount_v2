import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../accounting/domain/account.dart';
import '../../accounting/domain/ledger_repository.dart';

/// Profit figures for one period, derived only from posted ledger balances
/// (PRD section 7). Nothing here is hardcoded.
class PeriodFigures {
  const PeriodFigures({
    required this.netRevenue,
    required this.foodSales,
    required this.costOfSales,
    required this.foodCost,
    required this.operatingExpenses,
    required this.otherIncome,
    required this.otherExpenses,
  });

  factory PeriodFigures.fromBalances(Iterable<AccountBalance> balances) {
    var revenue = Money.zero;
    var food = Money.zero;
    var cos = Money.zero;
    var foodCost = Money.zero;
    var opex = Money.zero;
    var otherIn = Money.zero;
    var otherOut = Money.zero;

    for (final b in balances) {
      final creditSide = -b.net; // credit minus debit
      switch (b.account.subtype) {
        case AccountSubtype.operatingRevenue:
        case AccountSubtype.contraRevenue:
          revenue += creditSide;
        case AccountSubtype.otherIncome:
          otherIn += creditSide;
        case AccountSubtype.costOfSales:
          cos += b.net;
        case AccountSubtype.operatingExpense:
          opex += b.net;
        case AccountSubtype.otherExpense:
          otherOut += b.net;
        default:
          break;
      }
      if (b.account.code == '4000') food += creditSide;
      if (b.account.code == '5000') foodCost += b.net;
    }
    return PeriodFigures(
      netRevenue: revenue,
      foodSales: food,
      costOfSales: cos,
      foodCost: foodCost,
      operatingExpenses: opex,
      otherIncome: otherIn,
      otherExpenses: otherOut,
    );
  }

  /// Sales less discounts and returns.
  final Money netRevenue;

  /// Account 4000 Food Sales, net.
  final Money foodSales;
  final Money costOfSales;

  /// Account 5000 Cost of Goods Sold: Food.
  final Money foodCost;
  final Money operatingExpenses;
  final Money otherIncome;
  final Money otherExpenses;

  /// Gross Profit = Revenue − Cost of Goods Sold.
  Money get grossProfit => netRevenue - costOfSales;

  /// Net Profit = Gross Profit − Operating Expenses (+ other income − other
  /// expenses).
  Money get netProfit =>
      grossProfit - operatingExpenses + otherIncome - otherExpenses;

  /// Expenses shown on the dashboard: operating plus other expenses.
  Money get expenses => operatingExpenses + otherExpenses;

  /// (Food COGS ÷ Food Sales) × 100, or null when there are no food sales.
  Decimal? get foodCostPercent => safePercent(foodCost, foodSales);

  /// (Net Profit ÷ Revenue) × 100, or null when there is no revenue.
  Decimal? get profitMarginPercent => safePercent(netProfit, netRevenue);
}

class DashboardSummary {
  const DashboardSummary({required this.today, required this.monthToDate});

  final PeriodFigures today;
  final PeriodFigures monthToDate;
}
