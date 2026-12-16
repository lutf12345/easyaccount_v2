part of 'dashboard_view_model.dart';

class DashboardState {
  /// Lets [copyWith] set a nullable field back to null.
  static const Object _sentinel = Object();

  const DashboardState({
    this.trialBalance,
    this.today,
    this.yesterday,
    this.month,
    this.recentEntries = const [],
    this.lowStock = const [],
    this.isLoading = false,
    this.lastUpdated,
  });

  /// Trial balance as at today (before this year's closing): cash position.
  final TrialBalanceModel? trialBalance;

  /// Account movements today, yesterday and from the 1st of this month.
  final PeriodActivityModel? today;
  final PeriodActivityModel? yesterday;
  final PeriodActivityModel? month;

  /// Latest posted entries, newest first.
  final List<JournalEntryModel> recentEntries;

  /// Active items at or below their warning level.
  final List<InventoryItemModel> lowStock;
  final bool isLoading;
  final DateTime? lastUpdated;

  /// Cash and bank accounts with their balance now (debit-positive).
  List<TrialBalanceRow> get cashAccounts => [
        for (final r in trialBalance?.rows ?? const <TrialBalanceRow>[])
          if (r.isCash) r,
      ];

  /// All cash and bank money now, in sen.
  int get cashTotal => cashAccounts.fold(0, (s, r) => s + r.balance);

  int get salesToday => today?.netSales ?? 0;
  int get salesYesterday => yesterday?.netSales ?? 0;

  // Whole-business figures from the trial balance, in sen, normal side positive.
  int get revenue => trialBalance?.revenue ?? 0;
  int get expenses => trialBalance?.expenses ?? 0;
  int get netIncome => trialBalance?.netIncome ?? 0;
  int get assets => trialBalance?.assets ?? 0;
  int get liabilities => trialBalance?.liabilities ?? 0;
  int get equity => trialBalance?.equity ?? 0;

  /// Assets = Liabilities + Equity + (Revenue − Expenses).
  bool get equationHolds => assets == liabilities + equity + netIncome;

  DashboardState copyWith({
    Object? trialBalance = _sentinel,
    PeriodActivityModel? today,
    PeriodActivityModel? yesterday,
    PeriodActivityModel? month,
    List<JournalEntryModel>? recentEntries,
    List<InventoryItemModel>? lowStock,
    bool? isLoading,
    Object? lastUpdated = _sentinel,
  }) =>
      DashboardState(
        trialBalance:
            identical(trialBalance, _sentinel) ? this.trialBalance : trialBalance as TrialBalanceModel?,
        today: today ?? this.today,
        yesterday: yesterday ?? this.yesterday,
        month: month ?? this.month,
        recentEntries: recentEntries ?? this.recentEntries,
        lowStock: lowStock ?? this.lowStock,
        isLoading: isLoading ?? this.isLoading,
        lastUpdated: identical(lastUpdated, _sentinel) ? this.lastUpdated : lastUpdated as DateTime?,
      );
}
