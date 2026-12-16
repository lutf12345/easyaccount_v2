import 'permissions.dart';

class Business {
  const Business({
    required this.id,
    required this.name,
    this.timezone = 'Asia/Kuala_Lumpur',
  });

  final String id;
  final String name;
  final String timezone;
}

class AppUser {
  const AppUser({required this.id, required this.fullName, required this.email});

  final String id;
  final String fullName;
  final String email;
}

/// A signed-in user acting inside one business with one role.
class AppSession {
  const AppSession({
    required this.user,
    required this.business,
    required this.role,
    this.isPlatformAdmin = false,
  });

  final AppUser user;
  final Business business;
  final Role role;

  /// May approve new users and register shops, on top of [role].
  final bool isPlatformAdmin;
}

/// Where sessions come from. The demo implementation runs entirely on the
/// device; a Supabase implementation replaces it when the database is
/// connected (docs/PLAN.md roadmap).
abstract interface class AuthRepository {
  /// True when sign-in uses built-in demo users instead of real accounts.
  bool get isDemo;

  /// Demo users that can be picked on the sign-in screen (empty when
  /// [isDemo] is false).
  List<AppSession> get demoSessions;

  Future<AppSession> signInAsDemo(Role role);

  Future<void> signOut();
}

class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository({Business? business})
      : business = business ?? demoBusiness;

  static const demoBusiness = Business(
    id: '00000000-0000-4000-8000-000000000001',
    name: 'eazyAccounting Demo, Shah Alam',
  );

  final Business business;

  @override
  bool get isDemo => true;

  @override
  List<AppSession> get demoSessions => [
        AppSession(
          business: business,
          role: Role.owner,
          isPlatformAdmin: true,
          user: const AppUser(
            id: '00000000-0000-4000-8000-0000000000a1',
            fullName: 'Aisyah Rahman',
            email: 'owner@eazyaccounting.test',
          ),
        ),
        AppSession(
          business: business,
          role: Role.manager,
          user: const AppUser(
            id: '00000000-0000-4000-8000-0000000000a2',
            fullName: 'Daniel Lim',
            email: 'manager@eazyaccounting.test',
          ),
        ),
        AppSession(
          business: business,
          role: Role.cashier,
          user: const AppUser(
            id: '00000000-0000-4000-8000-0000000000a3',
            fullName: 'Priya Nair',
            email: 'cashier@eazyaccounting.test',
          ),
        ),
      ];

  @override
  Future<AppSession> signInAsDemo(Role role) async =>
      demoSessions.firstWhere((s) => s.role == role);

  @override
  Future<void> signOut() async {}
}
