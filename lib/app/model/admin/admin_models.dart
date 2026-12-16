import '../company/company_model.dart';

/// `profiles.status`: whether an account may use the app.
enum AccountStatus {
  /// Signed up, waiting for an admin.
  pending('pending'),

  /// Approved: the app works as normal.
  active('active'),

  /// Blocked by an admin.
  disabled('disabled');

  const AccountStatus(this.json);

  final String json;

  /// Unknown or missing values count as pending: never let someone in by accident.
  static AccountStatus fromJson(Object? value) => values.where((s) => s.json == value).firstOrNull ?? pending;
}

/// The signed-in user's own account, from `my_account()`.
class AccountModel {
  const AccountModel({required this.status, this.isAdmin = false, this.reason});

  final AccountStatus status;
  final bool isAdmin;

  /// Why the account was disabled, when an admin gave one.
  final String? reason;

  static AccountModel? fromJson(Object? json) {
    if (json is! Map) return null;
    final reason = json['reason'];
    return AccountModel(
      status: AccountStatus.fromJson(json['status']),
      isAdmin: json['is_admin'] == true,
      reason: reason is String && reason.trim().isNotEmpty ? reason.trim() : null,
    );
  }
}

/// One account in the admin's Users list, from `admin_list_users()`.
class AppUserModel {
  const AppUserModel({
    required this.userId,
    required this.status,
    this.email,
    this.fullName,
    this.isAdmin = false,
    this.reason,
    this.signedUpAt,
    this.companyName,
    this.role,
  });

  final String userId;
  final AccountStatus status;
  final String? email;
  final String? fullName;
  final bool isAdmin;
  final String? reason;
  final DateTime? signedUpAt;

  /// The shop they belong to, if any.
  final String? companyName;
  final MemberRole? role;

  /// Email, else name, else a dash: what dialogs call the person.
  String get displayName => email ?? fullName ?? '—';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return (email?.toLowerCase().contains(q) ?? false) ||
        (fullName?.toLowerCase().contains(q) ?? false) ||
        (companyName?.toLowerCase().contains(q) ?? false);
  }

  static AppUserModel? fromJson(Map<String, dynamic> json) {
    final id = json['user_id'];
    if (id is! String) return null;
    String? text(String key) {
      final v = json[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    final created = text('created_at');
    final role = text('role');
    return AppUserModel(
      userId: id,
      status: AccountStatus.fromJson(json['status']),
      email: text('email'),
      fullName: text('full_name'),
      isAdmin: json['is_admin'] == true,
      reason: text('status_reason'),
      signedUpAt: created == null ? null : DateTime.tryParse(created)?.toLocal(),
      companyName: text('company_name'),
      role: role == null ? null : MemberRole.fromJson(role),
    );
  }
}
