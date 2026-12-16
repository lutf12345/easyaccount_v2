import '../../utils/money.dart';
import '../account/account_model.dart';
import 'report_models.dart';

/// A row of `fiscal_years`, or a not-yet-created current year (null [id]).
class FiscalYearModel {
  const FiscalYearModel({
    required this.start,
    required this.end,
    this.id,
    this.isClosed = false,
    this.closedAt,
  });

  /// Null until the first entry posts into this year.
  final String? id;
  final DateTime start;
  final DateTime end;
  final bool isClosed;
  final DateTime? closedAt;

  bool contains(DateTime d) => !d.isBefore(start) && !d.isAfter(end);

  /// The year a company with [startMonth] is in on [day].
  factory FiscalYearModel.containing(DateTime day, int startMonth) {
    final year = day.month < startMonth ? day.year - 1 : day.year;
    final start = DateTime(year, startMonth);
    return FiscalYearModel(start: start, end: DateTime(year + 1, startMonth, 0));
  }

  static FiscalYearModel? fromJson(Map<String, dynamic> json) {
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final start = date(json['start_date']);
    final end = date(json['end_date']);
    if (start == null || end == null) return null;
    final closedAt = date(json['closed_at']);
    return FiscalYearModel(
      id: json['id']?.toString(),
      start: start,
      end: end,
      isClosed: json['is_closed'] == true,
      closedAt: closedAt?.toLocal(),
    );
  }
}

/// One line of a statement. [amount] in sen; negative for contra items
/// (shown in brackets), e.g. Accumulated Depreciation under assets.
class StatementLine {
  const StatementLine({required this.code, required this.name, required this.amount, this.accountId});

  final String? accountId;
  final String code;
  final String name;
  final int amount;
}

/// Statement of profit or loss, changes in equity and financial position for
/// one period, grouped by account sub-type in the study-guide layouts. Built
/// from two trial balances:
///   * [adjusted]: as at the period end, adjusted, before this year's closing;
///   * [opening]: as at the day before the period starts, everything included.
///
/// Every line amount is signed so the account's natural side for its section
/// is positive; contra accounts (sales returns, accumulated depreciation,
/// purchase returns) come out negative and print in brackets.
class FinancialStatements {
  FinancialStatements({required TrialBalanceModel adjusted, required TrialBalanceModel opening})
      : asOf = adjusted.asOf {
    List<StatementLine> lines(Set<AccountSubtype> subtypes) => [
          for (final r in adjusted.rows)
            if (subtypes.contains(r.subtype) && r.balance != 0)
              StatementLine(
                accountId: r.accountId,
                code: r.code,
                name: r.name,
                // Debit-natural sections (assets, expenses) are debit-positive.
                amount: r.type.normalBalance == BalanceSide.debit ? r.balance : -r.balance,
              ),
        ];

    sales = lines({AccountSubtype.sales});
    salesDeductions = lines({AccountSubtype.salesContra});
    costOfSales = lines({AccountSubtype.costOfSales});
    otherIncome = lines({AccountSubtype.otherIncome});
    expenses = lines({AccountSubtype.operatingExpense, AccountSubtype.financeCost, AccountSubtype.taxExpense});

    nonCurrentAssets = lines({
      AccountSubtype.nonCurrentAsset,
      AccountSubtype.intangibleAsset,
      AccountSubtype.longTermInvestment,
    });
    currentAssets = lines({AccountSubtype.currentAsset});
    nonCurrentLiabilities = lines({AccountSubtype.nonCurrentLiability});
    currentLiabilities = lines({AccountSubtype.currentLiability});

    final openingByAccount = {for (final r in opening.rows) r.accountId: r.balance};
    var openingEquity = 0, additions = 0, drawings = 0;
    for (final r in opening.rows.where((r) => r.type == AccountType.equity)) {
      openingEquity -= r.balance;
    }
    for (final r in adjusted.rows.where((r) => r.type == AccountType.equity)) {
      final change = r.balance - (openingByAccount[r.accountId] ?? 0); // debit-positive
      if (r.normalBalance == BalanceSide.credit) {
        additions -= change;
      } else {
        drawings += change;
      }
    }
    openingCapital = openingEquity;
    capitalIntroduced = additions;
    this.drawings = drawings;
  }

  final DateTime asOf;

  // Profit or loss
  late final List<StatementLine> sales;

  /// Sales returns and discounts: negative amounts.
  late final List<StatementLine> salesDeductions;
  late final List<StatementLine> costOfSales;
  late final List<StatementLine> otherIncome;

  /// Operating expenses, then finance costs and tax, in code order.
  late final List<StatementLine> expenses;

  // Financial position
  late final List<StatementLine> nonCurrentAssets;
  late final List<StatementLine> currentAssets;
  late final List<StatementLine> nonCurrentLiabilities;
  late final List<StatementLine> currentLiabilities;

  /// Owner's equity at the start of the period.
  late final int openingCapital;

  /// Capital put in during the period.
  late final int capitalIntroduced;

  /// Drawings during the period.
  late final int drawings;

  int get netRevenue => _sum(sales) + _sum(salesDeductions);
  int get totalCostOfSales => _sum(costOfSales);
  int get grossProfit => netRevenue - totalCostOfSales;
  int get totalOtherIncome => _sum(otherIncome);
  int get totalExpenses => _sum(expenses);
  int get netIncome => grossProfit + totalOtherIncome - totalExpenses;

  /// Every revenue account, net (what closing moves to Income Summary).
  int get totalRevenue => netRevenue + totalOtherIncome;

  /// Every expense account: cost of sales plus expenses.
  int get totalCostsAndExpenses => totalCostOfSales + totalExpenses;

  /// Capital before this period's profit and drawings.
  int get capitalBeforeProfit => openingCapital + capitalIntroduced;
  int get closingCapital => capitalBeforeProfit + netIncome - drawings;

  int get totalNonCurrentAssets => _sum(nonCurrentAssets);
  int get totalCurrentAssets => _sum(currentAssets);
  int get totalAssets => totalNonCurrentAssets + totalCurrentAssets;
  int get totalNonCurrentLiabilities => _sum(nonCurrentLiabilities);
  int get totalCurrentLiabilities => _sum(currentLiabilities);
  int get totalLiabilities => totalNonCurrentLiabilities + totalCurrentLiabilities;
  int get totalLiabilitiesAndEquity => totalLiabilities + closingCapital;

  /// Assets = Liabilities + Owner's equity.
  bool get balances => totalAssets == totalLiabilitiesAndEquity;

  static int _sum(List<StatementLine> lines) => lines.fold(0, (s, l) => s + l.amount);
}

/// One account's cash effect in the statement of cash flows: positive is
/// cash in, negative is cash out.
class CashFlowLine {
  const CashFlowLine({
    required this.accountId,
    required this.code,
    required this.name,
    required this.subtype,
    required this.activity,
    required this.amount,
  });

  final String accountId;
  final String code;
  final String name;
  final AccountSubtype subtype;
  final CashFlowActivity activity;
  final int amount;

  static CashFlowLine? fromJson(Map<String, dynamic> json) {
    final subtype = AccountSubtype.tryFromJson(json['subtype']);
    if (subtype == null) return null;
    return CashFlowLine(
      accountId: json['account_id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name'] is String ? json['name'] as String : '',
      subtype: subtype,
      activity: CashFlowActivity.tryFromJson(json['activity']) ?? subtype.defaultActivity,
      amount: Money.fromJson(json['amount']),
    );
  }
}

/// Statement of cash flows, direct method, for [from]..[to].
///
/// Operating cash is shown in the study-guide's three lines:
///   * received from customers: sales accounts and collections of
///     receivables (a non-cash current asset going down);
///   * paid to suppliers and employees: cost of sales, operating expenses,
///     current liabilities and non-cash current assets going up (stock,
///     prepayments);
///   * other: other income, finance costs, tax.
/// Investing and financing list each account.
class CashFlowStatement {
  CashFlowStatement({
    required this.from,
    required this.to,
    required this.openingCash,
    required this.closingCash,
    required List<CashFlowLine> lines,
  }) {
    var customers = 0, suppliers = 0, other = 0;
    final investing = <CashFlowLine>[], financing = <CashFlowLine>[];
    for (final l in lines) {
      switch (l.activity) {
        case CashFlowActivity.investing:
          investing.add(l);
        case CashFlowActivity.financing:
          financing.add(l);
        case CashFlowActivity.operating:
          switch (l.subtype) {
            case AccountSubtype.sales || AccountSubtype.salesContra:
              customers += l.amount;
            case AccountSubtype.currentAsset when l.amount > 0:
              customers += l.amount;
            case AccountSubtype.currentAsset ||
                  AccountSubtype.currentLiability ||
                  AccountSubtype.costOfSales ||
                  AccountSubtype.operatingExpense:
              suppliers += l.amount;
            default:
              other += l.amount;
          }
      }
    }
    receivedFromCustomers = customers;
    paidToSuppliersAndEmployees = suppliers;
    otherOperating = other;
    investingLines = investing;
    financingLines = financing;
  }

  factory CashFlowStatement.fromJson(Map<String, dynamic> json, {required DateTime from, required DateTime to}) {
    final raw = json['lines'];
    return CashFlowStatement(
      from: from,
      to: to,
      openingCash: Money.fromJson(json['opening_cash']),
      closingCash: Money.fromJson(json['closing_cash']),
      lines: raw is List
          ? raw.whereType<Map<String, dynamic>>().map(CashFlowLine.fromJson).whereType<CashFlowLine>().toList()
          : const [],
    );
  }

  final DateTime from;
  final DateTime to;
  final int openingCash;
  final int closingCash;

  late final int receivedFromCustomers;
  late final int paidToSuppliersAndEmployees;
  late final int otherOperating;
  late final List<CashFlowLine> investingLines;
  late final List<CashFlowLine> financingLines;

  int get netOperating => receivedFromCustomers + paidToSuppliersAndEmployees + otherOperating;
  int get netInvesting => investingLines.fold(0, (s, l) => s + l.amount);
  int get netFinancing => financingLines.fold(0, (s, l) => s + l.amount);
  int get netChange => netOperating + netInvesting + netFinancing;

  /// Opening + net change = closing cash per the ledger.
  bool get reconciles => openingCash + netChange == closingCash;
}

/// One account across the 10 worksheet columns. Each pair is (debit, credit)
/// in sen, at most one of them non-zero.
class WorksheetRow {
  WorksheetRow({
    required this.accountId,
    required this.code,
    required this.name,
    required this.type,
    required this.unadjusted,
    required this.adjusted,
  });

  final String accountId;
  final String code;
  final String name;
  final AccountType type;

  /// Debit-positive balances.
  final int unadjusted;
  final int adjusted;

  int get adjustment => adjusted - unadjusted;

  bool get isIncomeStatement => type == AccountType.revenue || type == AccountType.expense;

  static (int, int) split(int balance) => balance >= 0 ? (balance, 0) : (0, -balance);

  (int, int) get trialBalance => split(unadjusted);
  (int, int) get adjustments => split(adjustment);
  (int, int) get adjustedTrialBalance => split(adjusted);
  (int, int) get incomeStatement => isIncomeStatement ? split(adjusted) : (0, 0);
  (int, int) get balanceSheet => isIncomeStatement ? (0, 0) : split(adjusted);
}

/// The 10-column worksheet: trial balance, adjustments, adjusted trial
/// balance, income statement and balance sheet columns.
class WorksheetModel {
  WorksheetModel({required TrialBalanceModel unadjusted, required TrialBalanceModel adjusted})
      : asOf = adjusted.asOf {
    final before = {for (final r in unadjusted.rows) r.accountId: r};
    final after = {for (final r in adjusted.rows) r.accountId: r};
    final ids = {...before.keys, ...after.keys};
    rows = [
      for (final id in ids)
        if ((before[id]?.balance ?? 0) != 0 || (after[id]?.balance ?? 0) != 0)
          WorksheetRow(
            accountId: id,
            code: (after[id] ?? before[id])!.code,
            name: (after[id] ?? before[id])!.name,
            type: (after[id] ?? before[id])!.type,
            unadjusted: before[id]?.balance ?? 0,
            adjusted: after[id]?.balance ?? 0,
          ),
    ]..sort((a, b) => a.code.compareTo(b.code));
  }

  final DateTime asOf;
  late final List<WorksheetRow> rows;

  (int, int) _total((int, int) Function(WorksheetRow) column) =>
      rows.fold((0, 0), (t, r) => (t.$1 + column(r).$1, t.$2 + column(r).$2));

  (int, int) get trialBalanceTotal => _total((r) => r.trialBalance);
  (int, int) get adjustmentsTotal => _total((r) => r.adjustments);
  (int, int) get adjustedTotal => _total((r) => r.adjustedTrialBalance);
  (int, int) get incomeStatementTotal => _total((r) => r.incomeStatement);
  (int, int) get balanceSheetTotal => _total((r) => r.balanceSheet);

  /// Income statement credits − debits. Positive = profit.
  int get netIncome => incomeStatementTotal.$2 - incomeStatementTotal.$1;

  /// Every pair agrees once net income is added to the short side.
  bool get balances {
    bool eq((int, int) t) => t.$1 == t.$2;
    final bs = balanceSheetTotal;
    return eq(trialBalanceTotal) &&
        eq(adjustmentsTotal) &&
        eq(adjustedTotal) &&
        bs.$1 == bs.$2 + netIncome;
  }
}
