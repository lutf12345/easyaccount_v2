enum AccountType { asset, liability, equity, revenue, expense }

enum NormalBalance { debit, credit }

/// Finer classification used to lay out the financial statements.
enum AccountSubtype {
  currentAsset,
  nonCurrentAsset,
  contraAsset,
  currentLiability,
  nonCurrentLiability,
  equity,
  contraEquity,
  operatingRevenue,
  contraRevenue,
  otherIncome,
  costOfSales,
  operatingExpense,
  otherExpense;

  /// snake_case name used in the database.
  String get dbName =>
      name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
}

/// Section of the statement of cash flows an account's movements belong to.
enum CashFlowCategory { cash, operating, investing, financing }

class Account {
  const Account({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.subtype,
    required this.normalBalance,
    required this.cashFlowCategory,
    this.isSystem = false,
    this.isActive = true,
  });

  final String id;

  /// Four-digit code, unique per business (the "Folio" column).
  final String code;
  final String name;
  final AccountType type;
  final AccountSubtype subtype;
  final NormalBalance normalBalance;
  final CashFlowCategory cashFlowCategory;

  /// Used by posting functions; can be renamed but not removed.
  final bool isSystem;
  final bool isActive;

  String get label => '$code $name';

  Account copyWith({String? name, bool? isActive}) => Account(
        id: id,
        code: code,
        name: name ?? this.name,
        type: type,
        subtype: subtype,
        normalBalance: normalBalance,
        cashFlowCategory: cashFlowCategory,
        isSystem: isSystem,
        isActive: isActive ?? this.isActive,
      );
}

extension AccountSubtypeRules on AccountSubtype {
  AccountType get type => switch (this) {
        AccountSubtype.currentAsset ||
        AccountSubtype.nonCurrentAsset ||
        AccountSubtype.contraAsset =>
          AccountType.asset,
        AccountSubtype.currentLiability || AccountSubtype.nonCurrentLiability => AccountType.liability,
        AccountSubtype.equity || AccountSubtype.contraEquity => AccountType.equity,
        AccountSubtype.operatingRevenue ||
        AccountSubtype.contraRevenue ||
        AccountSubtype.otherIncome =>
          AccountType.revenue,
        AccountSubtype.costOfSales ||
        AccountSubtype.operatingExpense ||
        AccountSubtype.otherExpense =>
          AccountType.expense,
      };

  /// Contra accounts sit on the opposite side to their type.
  NormalBalance get normalBalance => switch (this) {
        AccountSubtype.contraAsset ||
        AccountSubtype.currentLiability ||
        AccountSubtype.nonCurrentLiability ||
        AccountSubtype.equity ||
        AccountSubtype.operatingRevenue ||
        AccountSubtype.otherIncome =>
          NormalBalance.credit,
        _ => NormalBalance.debit,
      };

  /// First digit of codes for this kind of account in the default chart.
  Set<String> get codePrefixes => switch (type) {
        AccountType.asset => {'1'},
        AccountType.liability => {'2'},
        AccountType.equity => {'3'},
        AccountType.revenue => {'4', '7'},
        AccountType.expense => {'5', '6', '7'},
      };

  String get label => switch (this) {
        AccountSubtype.currentAsset => 'Current asset',
        AccountSubtype.nonCurrentAsset => 'Non-current asset',
        AccountSubtype.contraAsset => 'Contra asset (e.g. accumulated depreciation)',
        AccountSubtype.currentLiability => 'Current liability',
        AccountSubtype.nonCurrentLiability => 'Non-current liability',
        AccountSubtype.equity => 'Equity',
        AccountSubtype.contraEquity => 'Drawings',
        AccountSubtype.operatingRevenue => 'Revenue',
        AccountSubtype.contraRevenue => 'Returns and discounts',
        AccountSubtype.otherIncome => 'Other income',
        AccountSubtype.costOfSales => 'Cost of sales',
        AccountSubtype.operatingExpense => 'Operating expense',
        AccountSubtype.otherExpense => 'Other expense',
      };
}
