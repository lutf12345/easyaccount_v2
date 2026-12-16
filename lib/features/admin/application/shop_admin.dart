import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../domain/shop_registration.dart';

/// Registering shops and deciding who may use the app. Each method matches a
/// function in supabase/migrations/20261213001000_shop_registrations.sql.
abstract interface class ShopAdmin {
  /// A new user asks for an account and a shop (`request_shop`).
  Future<ShopRegistration> request(ShopApplication application);

  /// Every registration, newest first. Admin only (`shop_registrations`).
  Future<List<ShopRegistration>> list(AppSession actor);

  /// The admin registers a shop; it is approved at once (`register_shop`).
  Future<ShopRegistration> register(AppSession actor, ShopApplication application);

  /// Creates the shop and makes the applicant its owner (`approve_shop`).
  Future<ShopRegistration> approve(AppSession actor, String id);

  /// `reject_shop`
  Future<ShopRegistration> reject(AppSession actor, String id, String reason);

  /// Blocks everyone in the shop from the app. Records are kept
  /// (`suspend_shop`).
  Future<ShopRegistration> suspend(AppSession actor, String id, String reason);

  /// `restore_shop`
  Future<ShopRegistration> restore(AppSession actor, String id);
}

/// Keeps registrations in memory and applies the same rules as the database.
class DemoShopAdmin implements ShopAdmin {
  DemoShopAdmin({required AuditLog audit, required Clock clock})
      : _audit = audit,
        _clock = clock;

  static const _uuid = Uuid();

  final AuditLog _audit;
  final Clock _clock;
  final _all = <String, ShopRegistration>{};

  /// Demo mode only: the accounts to show on the sign-in screen.
  List<ShopRegistration> get accounts => List.unmodifiable(_all.values);

  /// Demo mode only: the session for an approved shop owner.
  AppSession signIn(String id) {
    final r = _find(id);
    switch (r.status) {
      case RegistrationStatus.approved:
        return AppSession(
          user: AppUser(
              id: r.userId, fullName: r.application.ownerName, email: r.application.email),
          business: Business(id: r.shopId!, name: r.application.shopName),
          role: Role.owner,
        );
      case RegistrationStatus.pending:
        throw const RegistrationException('This account is still waiting for approval.');
      case RegistrationStatus.rejected:
        throw RegistrationException('This registration was rejected: ${r.reason}');
      case RegistrationStatus.suspended:
        throw RegistrationException('This shop is suspended: ${r.reason}');
    }
  }

  @override
  Future<ShopRegistration> request(ShopApplication application) async {
    _validate(application);
    final earlier = _byEmail(application.email);
    if (earlier != null && earlier.status != RegistrationStatus.rejected) {
      throw RegistrationException(earlier.status == RegistrationStatus.pending
          ? 'This email already has a request waiting for approval.'
          : 'This email is already registered.');
    }
    final r = ShopRegistration(
      id: earlier?.id ?? _uuid.v4(),
      userId: earlier?.userId ?? _uuid.v4(),
      application: application,
      status: RegistrationStatus.pending,
      requestedAt: _clock(),
    );
    return _save(r, 'shop.requested', r.userId);
  }

  @override
  Future<List<ShopRegistration>> list(AppSession actor) async {
    _requireAdmin(actor);
    return _all.values.toList()..sort((a, b) => b.requestedAt.compareTo(a.requestedAt));
  }

  @override
  Future<ShopRegistration> register(AppSession actor, ShopApplication application) async {
    _requireAdmin(actor);
    _validate(application);
    final earlier = _byEmail(application.email);
    if (earlier != null && earlier.status != RegistrationStatus.rejected) {
      throw RegistrationException(earlier.status == RegistrationStatus.pending
          ? 'This email has a request waiting. Approve that one instead.'
          : 'This email is already registered.');
    }
    final r = ShopRegistration(
      id: earlier?.id ?? _uuid.v4(),
      userId: earlier?.userId ?? _uuid.v4(),
      shopId: _uuid.v4(),
      application: application,
      status: RegistrationStatus.approved,
      requestedAt: _clock(),
      decidedAt: _clock(),
    );
    return _save(r, 'shop.registered', actor.user.id);
  }

  @override
  Future<ShopRegistration> approve(AppSession actor, String id) async => _decide(
      actor, id, RegistrationStatus.approved, 'shop.approved',
      from: RegistrationStatus.pending);

  @override
  Future<ShopRegistration> reject(AppSession actor, String id, String reason) async => _decide(
      actor, id, RegistrationStatus.rejected, 'shop.rejected',
      from: RegistrationStatus.pending, reason: reason);

  @override
  Future<ShopRegistration> suspend(AppSession actor, String id, String reason) async => _decide(
      actor, id, RegistrationStatus.suspended, 'shop.suspended',
      from: RegistrationStatus.approved, reason: reason);

  @override
  Future<ShopRegistration> restore(AppSession actor, String id) async => _decide(
      actor, id, RegistrationStatus.approved, 'shop.restored',
      from: RegistrationStatus.suspended);

  ShopRegistration _decide(
    AppSession actor,
    String id,
    RegistrationStatus to,
    String action, {
    required RegistrationStatus from,
    String? reason,
  }) {
    _requireAdmin(actor);
    final r = _find(id);
    if (r.status != from) {
      throw RegistrationException(
          'This registration is "${r.status.label}" now. Refresh the list.');
    }
    if (reason != null && reason.trim().isEmpty) {
      throw const RegistrationException('Give a reason. The shop owner will see it.');
    }
    return _save(
      ShopRegistration(
        id: r.id,
        userId: r.userId,
        application: r.application,
        requestedAt: r.requestedAt,
        status: to,
        shopId: r.shopId ?? (to == RegistrationStatus.approved ? _uuid.v4() : null),
        decidedAt: _clock(),
        reason: reason?.trim() ?? '',
      ),
      action,
      actor.user.id,
    );
  }

  ShopRegistration _save(ShopRegistration r, String action, String actorId) {
    _all[r.id] = r;
    _audit.record(action, actorId: actorId, recordId: r.id, details: {
      'shop': r.application.shopName,
      'status': r.status.name,
      if (r.reason.isNotEmpty) 'reason': r.reason,
    });
    return r;
  }

  ShopRegistration _find(String id) =>
      _all[id] ?? (throw const RegistrationException('Registration not found.'));

  ShopRegistration? _byEmail(String email) =>
      _all.values.where((r) => r.application.email == email).firstOrNull;

  static void _validate(ShopApplication a) {
    final problems = a.validate();
    if (problems.isNotEmpty) throw RegistrationException(problems.values.first);
  }

  static void _requireAdmin(AppSession actor) {
    if (!actor.isPlatformAdmin) {
      throw const RegistrationException('Only the app admin can do this.');
    }
  }
}
