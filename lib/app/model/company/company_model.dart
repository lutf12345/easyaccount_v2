/// What a role may do; mirrors `public.can()` in Postgres.
enum Permission { books, sell, undoSale, expenses, pay, stock, menu, audit, members }

/// The signed-in user's role in a company (`member_role` in Postgres).
enum MemberRole {
  owner('owner'),
  manager('manager'),
  accountant('accountant'),
  cashier('cashier'),
  inventoryStaff('inventory_staff'),
  viewer('viewer'),
  unknown('');

  const MemberRole(this.json);

  final String json;

  static MemberRole fromJson(Object? value) => values.where((r) => r.json == value && r != unknown).firstOrNull ?? unknown;

  /// Roles the owner can give someone.
  static const List<MemberRole> assignable = [manager, accountant, cashier, inventoryStaff, viewer];

  bool can(Permission p) => switch (p) {
        Permission.books => this == owner || this == accountant,
        Permission.sell => this == owner || this == manager || this == accountant || this == cashier,
        Permission.undoSale || Permission.expenses || Permission.pay || Permission.menu || Permission.audit =>
          this == owner || this == manager || this == accountant,
        Permission.stock => this == owner || this == manager || this == accountant || this == inventoryStaff,
        Permission.members => this == owner,
      };

  /// Matches the `accounts_insert/update/delete` RLS policies.
  bool get canEditBooks => can(Permission.books);
}

/// A row of the `companies` table.
class CompanyModel {
  const CompanyModel({
    required this.id,
    required this.name,
    this.registrationNo,
    this.currency = 'MYR',
    this.fiscalYearStartMonth = 1,
    this.onboardedAt,
  });

  final String id;
  final String name;
  final String? registrationNo;
  final String currency;

  /// 1 = January.
  final int fiscalYearStartMonth;

  /// Null until the owner finishes the shop setup questions.
  final DateTime? onboardedAt;
  bool get isOnboarded => onboardedAt != null;

  factory CompanyModel.fromJson(Map<String, dynamic> json) {
    final month = json['fiscal_year_start_month'];
    final regNo = json['registration_no'];
    final currency = json['currency'];
    final onboarded = json['onboarded_at'];
    return CompanyModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] is String ? json['name'] as String : '',
      registrationNo: regNo is String && regNo.isNotEmpty ? regNo : null,
      currency: currency is String && currency.isNotEmpty ? currency.trim() : 'MYR',
      fiscalYearStartMonth: month is int && month >= 1 && month <= 12 ? month : 1,
      onboardedAt: onboarded is String ? DateTime.tryParse(onboarded) : null,
    );
  }
}

/// The signed-in user's company together with their role in it.
class MembershipModel {
  const MembershipModel({required this.company, required this.role});

  final CompanyModel company;
  final MemberRole role;

  /// Parses a `company_members` row selected as `role, companies(*)`.
  /// Returns null when the embedded company is missing.
  static MembershipModel? fromJson(Map<String, dynamic> json) {
    final company = json['companies'];
    if (company is! Map<String, dynamic>) return null;
    return MembershipModel(
      company: CompanyModel.fromJson(company),
      role: MemberRole.fromJson(json['role']),
    );
  }
}
