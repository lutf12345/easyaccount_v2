/// Debit or credit (`balance_side` in Postgres).
enum BalanceSide {
  debit,
  credit;

  static BalanceSide fromJson(Object? value) =>
      value == 'credit' ? BalanceSide.credit : BalanceSide.debit;

  String toJson() => name;

  BalanceSide get opposite => this == debit ? credit : debit;
}

/// The five account classes (`account_type` in Postgres), in statement order.
enum AccountType {
  asset,
  liability,
  equity,
  revenue,
  expense;

  /// Null for a value this app doesn't know.
  static AccountType? tryFromJson(Object? value) => switch (value) {
        'asset' => AccountType.asset,
        'liability' => AccountType.liability,
        'equity' => AccountType.equity,
        'revenue' => AccountType.revenue,
        'expense' => AccountType.expense,
        _ => null,
      };

  String toJson() => name;

  /// Assets and expenses increase on the debit side; the rest on the credit side.
  BalanceSide get normalBalance =>
      this == asset || this == expense ? BalanceSide.debit : BalanceSide.credit;
}

/// Where an account sits in the statements (`account_subtype` in Postgres).
/// Each sub-type belongs to exactly one [AccountType].
enum AccountSubtype {
  currentAsset(AccountType.asset, 'current_asset'),
  nonCurrentAsset(AccountType.asset, 'non_current_asset'),
  intangibleAsset(AccountType.asset, 'intangible_asset'),
  longTermInvestment(AccountType.asset, 'long_term_investment'),
  currentLiability(AccountType.liability, 'current_liability'),
  nonCurrentLiability(AccountType.liability, 'non_current_liability'),
  capital(AccountType.equity, 'capital'),
  drawings(AccountType.equity, 'drawings'),
  incomeSummary(AccountType.equity, 'income_summary'),
  shareCapital(AccountType.equity, 'share_capital'),
  reserve(AccountType.equity, 'reserve'),
  retainedEarnings(AccountType.equity, 'retained_earnings'),
  dividends(AccountType.equity, 'dividends'),
  sales(AccountType.revenue, 'sales'),
  salesContra(AccountType.revenue, 'sales_contra'),
  otherIncome(AccountType.revenue, 'other_income'),
  costOfSales(AccountType.expense, 'cost_of_sales'),
  operatingExpense(AccountType.expense, 'operating_expense'),
  financeCost(AccountType.expense, 'finance_cost'),
  taxExpense(AccountType.expense, 'tax_expense');

  const AccountSubtype(this.type, this.json);

  final AccountType type;
  final String json;

  static AccountSubtype? tryFromJson(Object? value) {
    for (final s in values) {
      if (s.json == value) return s;
    }
    return null;
  }

  String toJson() => json;

  static List<AccountSubtype> of(AccountType type) => [for (final s in values) if (s.type == type) s];

  /// Used when a row has no sub-type (or one this app doesn't know).
  static AccountSubtype defaultFor(AccountType type) => switch (type) {
        AccountType.asset => currentAsset,
        AccountType.liability => currentLiability,
        AccountType.equity => capital,
        AccountType.revenue => sales,
        AccountType.expense => operatingExpense,
      };

  /// Sub-types a sole proprietor's books use; the rest stay available for
  /// accounts picked from the template library.
  bool get isCompanyOnly =>
      this == shareCapital || this == reserve || this == retainedEarnings || this == dividends;

  /// Cash flow section unless the account overrides it.
  CashFlowActivity get defaultActivity => switch (this) {
        nonCurrentAsset || intangibleAsset || longTermInvestment => CashFlowActivity.investing,
        nonCurrentLiability || capital || drawings || shareCapital || dividends => CashFlowActivity.financing,
        _ => CashFlowActivity.operating,
      };
}

/// Section of the statement of cash flows (`cash_flow_activity` in Postgres).
enum CashFlowActivity {
  operating,
  investing,
  financing;

  static CashFlowActivity? tryFromJson(Object? value) => switch (value) {
        'operating' => operating,
        'investing' => investing,
        'financing' => financing,
        _ => null,
      };

  String toJson() => name;
}

/// Type and sub-type from a JSON row; the sub-type falls back to the type's
/// default when missing or not matching.
(AccountType, AccountSubtype)? accountClassOf(Map<String, dynamic> json) {
  final type = AccountType.tryFromJson(json['type']);
  if (type == null) return null;
  final subtype = AccountSubtype.tryFromJson(json['subtype']);
  return (type, subtype != null && subtype.type == type ? subtype : AccountSubtype.defaultFor(type));
}

/// A row of the `accounts` table (one line of the chart of accounts).
class AccountModel {
  const AccountModel({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.normalBalance,
    AccountSubtype? subtype,
    this.description,
    this.isActive = true,
    this.isCash = false,
    this.cashFlowActivity,
    this.systemKey,
  }) : _subtype = subtype;

  final String id;
  final String code;
  final String name;
  final AccountType type;
  final AccountSubtype? _subtype;
  AccountSubtype get subtype => _subtype ?? AccountSubtype.defaultFor(type);
  final BalanceSide normalBalance;

  /// Cash flow section after the override.
  CashFlowActivity get activity => cashFlowActivity ?? subtype.defaultActivity;

  /// Plain-language hint, e.g. "Money in the cash drawer".
  final String? description;
  final bool isActive;

  /// Cash or cash equivalent: what the cash flow statement explains.
  final bool isCash;

  /// Override of the cash flow section; null = [AccountSubtype.defaultActivity].
  final CashFlowActivity? cashFlowActivity;

  /// Set on accounts the app relies on (cash drawer, sales, cost of sales, …).
  /// Their classification is fixed and they can't be deleted or deactivated.
  final String? systemKey;

  bool get isSystem => systemKey != null;

  /// Balance opposite to its type, e.g. Accumulated Depreciation, Drawings.
  bool get isContra => normalBalance != type.normalBalance;

  /// Returns null for rows whose type this app doesn't know.
  static AccountModel? fromJson(Map<String, dynamic> json) {
    final cls = accountClassOf(json);
    if (cls == null) return null;
    final (type, subtype) = cls;
    final description = json['description'];
    final systemKey = json['system_key'];
    return AccountModel(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name'] is String ? json['name'] as String : '',
      type: type,
      subtype: subtype,
      normalBalance: json['normal_balance'] == null
          ? type.normalBalance
          : BalanceSide.fromJson(json['normal_balance']),
      description: description is String && description.isNotEmpty ? description : null,
      isActive: json['is_active'] is bool ? json['is_active'] as bool : true,
      isCash: json['is_cash'] == true,
      cashFlowActivity: CashFlowActivity.tryFromJson(json['cash_flow_activity']),
      systemKey: systemKey is String && systemKey.isNotEmpty ? systemKey : null,
    );
  }

  AccountModel copyWith({bool? isActive}) => AccountModel(
        id: id,
        code: code,
        name: name,
        type: type,
        subtype: subtype,
        normalBalance: normalBalance,
        description: description,
        isActive: isActive ?? this.isActive,
        isCash: isCash,
        cashFlowActivity: cashFlowActivity,
        systemKey: systemKey,
      );
}

/// What the account form submits, for both create and edit.
class AccountDraft {
  const AccountDraft({
    required this.code,
    required this.name,
    required this.subtype,
    required this.isContra,
    this.description,
    this.isActive = true,
    this.isCash = false,
    this.cashFlowActivity,
  });

  final String code;
  final String name;
  final AccountSubtype subtype;
  final bool isContra;
  final String? description;
  final bool isActive;
  final bool isCash;
  final CashFlowActivity? cashFlowActivity;

  AccountType get type => subtype.type;

  BalanceSide get normalBalance =>
      isContra ? type.normalBalance.opposite : type.normalBalance;

  /// Columns for insert/update. `company_id` is added by the service on insert.
  Map<String, dynamic> toJson() {
    final desc = description?.trim();
    return {
      'code': code.trim(),
      'name': name.trim(),
      'type': type.toJson(),
      'subtype': subtype.toJson(),
      'normal_balance': normalBalance.toJson(),
      'description': desc == null || desc.isEmpty ? null : desc,
      'is_active': isActive,
      'is_cash': isCash && subtype == AccountSubtype.currentAsset,
      'cash_flow_activity': cashFlowActivity?.toJson(),
    };
  }
}

/// A row of the global `account_templates` library (every account from the
/// course reference lists, classified).
class AccountTemplateModel {
  const AccountTemplateModel({
    required this.name,
    required this.subtype,
    required this.normalBalance,
    this.isCash = false,
    this.cashFlowActivity,
  });

  final String name;
  final AccountSubtype subtype;
  final BalanceSide normalBalance;
  final bool isCash;
  final CashFlowActivity? cashFlowActivity;

  AccountType get type => subtype.type;
  bool get isContra => normalBalance != type.normalBalance;

  static AccountTemplateModel? fromJson(Map<String, dynamic> json) {
    final cls = accountClassOf(json);
    final name = json['name'];
    if (cls == null || name is! String || name.isEmpty) return null;
    final (type, subtype) = cls;
    return AccountTemplateModel(
      name: name,
      subtype: subtype,
      normalBalance: json['normal_balance'] == null ? type.normalBalance : BalanceSide.fromJson(json['normal_balance']),
      isCash: json['is_cash'] == true,
      cashFlowActivity: CashFlowActivity.tryFromJson(json['cash_flow_activity']),
    );
  }
}
