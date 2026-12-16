part of 'chart_of_accounts_view_model.dart';

class ChartOfAccountsState {
  const ChartOfAccountsState({
    this.accounts = const [],
    this.isLoading = false,
    this.isSaving = false,
    this.hasLoaded = false,
    this.query = '',
    this.showInactive = false,
    this.templates = const [],
  });

  /// Every account of the company, sorted by code.
  final List<AccountModel> accounts;
  final bool isLoading;
  final bool isSaving;
  final bool hasLoaded;

  /// Search text matched against code and name.
  final String query;
  final bool showInactive;

  /// The account template library; empty until first needed.
  final List<AccountTemplateModel> templates;

  /// Code ranges of the starter chart, per sub-type.
  static const Map<AccountSubtype, (int, int)> codeRanges = {
    AccountSubtype.currentAsset: (1000, 1499),
    AccountSubtype.nonCurrentAsset: (1500, 1899),
    AccountSubtype.intangibleAsset: (1900, 1949),
    AccountSubtype.longTermInvestment: (1950, 1999),
    AccountSubtype.currentLiability: (2000, 2499),
    AccountSubtype.nonCurrentLiability: (2500, 2999),
    AccountSubtype.capital: (3000, 3099),
    AccountSubtype.drawings: (3100, 3199),
    AccountSubtype.shareCapital: (3200, 3299),
    AccountSubtype.reserve: (3300, 3399),
    AccountSubtype.retainedEarnings: (3400, 3499),
    AccountSubtype.dividends: (3500, 3599),
    AccountSubtype.incomeSummary: (3900, 3999),
    AccountSubtype.sales: (4000, 4009),
    AccountSubtype.salesContra: (4010, 4899),
    AccountSubtype.otherIncome: (4900, 4999),
    AccountSubtype.costOfSales: (5000, 5999),
    AccountSubtype.operatingExpense: (6000, 7999),
    AccountSubtype.financeCost: (8000, 8499),
    AccountSubtype.taxExpense: (8500, 8999),
  };

  /// Next free numeric code in the sub-type's range, in steps of 10 after the
  /// highest one used (then 1 if that runs out). Null when the range is full.
  String? suggestCode(AccountSubtype subtype) {
    final (lo, hi) = codeRanges[subtype]!;
    final used = {for (final a in accounts) int.tryParse(a.code)}.whereType<int>().toSet();
    final inRange = used.where((c) => c >= lo && c <= hi);
    if (inRange.isEmpty) return '$lo';
    final top = inRange.reduce((a, b) => a > b ? a : b);
    final next = (top ~/ 10 + 1) * 10;
    if (next <= hi && !used.contains(next)) return '$next';
    for (var c = lo; c <= hi; c++) {
      if (!used.contains(c)) return '$c';
    }
    return null;
  }

  /// Accounts after search and the inactive filter, grouped by sub-type in
  /// statement order. Groups with no matching account are left out. Search
  /// also matches the plain-language description.
  Map<AccountSubtype, List<AccountModel>> get groups {
    final q = query.trim().toLowerCase();
    final result = <AccountSubtype, List<AccountModel>>{};
    for (final subtype in AccountSubtype.values) {
      final matches = accounts
          .where((a) =>
              a.subtype == subtype &&
              (showInactive || a.isActive) &&
              (q.isEmpty ||
                  a.code.toLowerCase().contains(q) ||
                  a.name.toLowerCase().contains(q) ||
                  (a.description?.toLowerCase().contains(q) ?? false)))
          .toList();
      if (matches.isNotEmpty) result[subtype] = matches;
    }
    return result;
  }

  ChartOfAccountsState copyWith({
    List<AccountModel>? accounts,
    bool? isLoading,
    bool? isSaving,
    bool? hasLoaded,
    String? query,
    bool? showInactive,
    List<AccountTemplateModel>? templates,
  }) =>
      ChartOfAccountsState(
        accounts: accounts ?? this.accounts,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
        hasLoaded: hasLoaded ?? this.hasLoaded,
        query: query ?? this.query,
        showInactive: showInactive ?? this.showInactive,
        templates: templates ?? this.templates,
      );
}
