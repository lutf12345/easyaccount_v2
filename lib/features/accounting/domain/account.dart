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
}
