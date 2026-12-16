import '../company/company_model.dart';

/// A row of `company_members`.
class MemberModel {
  const MemberModel({required this.userId, required this.role, this.email, this.joinedAt});

  final String userId;
  final MemberRole role;
  final String? email;
  final DateTime? joinedAt;

  static MemberModel? fromJson(Map<String, dynamic> json) {
    final id = json['user_id'];
    if (id is! String) return null;
    final email = json['email'];
    final created = json['created_at'];
    return MemberModel(
      userId: id,
      role: MemberRole.fromJson(json['role']),
      email: email is String && email.isNotEmpty ? email : null,
      joinedAt: created is String ? DateTime.tryParse(created)?.toLocal() : null,
    );
  }
}

/// An unused invite code.
class InviteModel {
  const InviteModel({required this.code, required this.role, required this.expiresAt});

  final String code;
  final MemberRole role;
  final DateTime expiresAt;

  static InviteModel? fromJson(Map<String, dynamic> json) {
    final code = json['code'];
    final expires = json['expires_at'] is String ? DateTime.tryParse(json['expires_at'] as String) : null;
    if (code is! String || expires == null) return null;
    return InviteModel(code: code, role: MemberRole.fromJson(json['role']), expiresAt: expires.toLocal());
  }
}

/// A row of `audit_logs`.
class AuditLogModel {
  const AuditLogModel({
    required this.action,
    required this.summary,
    required this.at,
    this.actorEmail,
    this.details = const {},
  });

  /// sale_voided, price_changed, member_joined, …
  final String action;
  final String summary;
  final DateTime at;
  final String? actorEmail;
  final Map<String, dynamic> details;

  static AuditLogModel? fromJson(Map<String, dynamic> json) {
    final at = json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String) : null;
    final action = json['action'];
    if (at == null || action is! String) return null;
    final email = json['actor_email'];
    final details = json['details'];
    return AuditLogModel(
      action: action,
      summary: json['summary']?.toString() ?? '',
      at: at.toLocal(),
      actorEmail: email is String && email.isNotEmpty ? email : null,
      details: details is Map<String, dynamic> ? details : const {},
    );
  }
}
