import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audit/audit_log.dart';
import 'permissions.dart';
import 'session.dart';

final authRepositoryProvider =
    Provider<AuthRepository>((ref) => DemoAuthRepository());

/// The signed-in session, or null when signed out.
class SessionController extends Notifier<AppSession?> {
  @override
  AppSession? build() => null;

  Future<void> signInAsDemo(Role role) async {
    start(await ref.read(authRepositoryProvider).signInAsDemo(role));
  }

  /// Signs in with a session that has already been checked.
  void start(AppSession session) {
    ref.read(auditLogProvider).record('auth.signed_in',
        actorId: session.user.id, details: {'role': session.role.name});
    state = session;
  }

  Future<void> signOut() async {
    final current = state;
    await ref.read(authRepositoryProvider).signOut();
    if (current != null) {
      ref.read(auditLogProvider).record('auth.signed_out',
          actorId: current.user.id);
    }
    state = null;
  }
}

final sessionProvider =
    NotifierProvider<SessionController, AppSession?>(SessionController.new);

/// The shop whose records are in use. Signed out in demo mode, it is the
/// demo shop.
final currentShopIdProvider = Provider<String>((ref) =>
    ref.watch(sessionProvider.select((s) => s?.business.id)) ??
    DemoAuthRepository.demoBusiness.id);

final _savedPolicies = Provider<Map<String, PermissionPolicy>>((ref) => {});

/// The business's permission policy. Only users with `users.manage`
/// (the owner) may change it.
class PermissionPolicyController extends Notifier<PermissionPolicy> {
  @override
  PermissionPolicy build() =>
      ref.read(_savedPolicies)[ref.watch(currentShopIdProvider)] ??
      PermissionPolicy.defaults();

  void setGrant(Role role, Permission permission, bool granted) {
    final session = ref.read(sessionProvider);
    if (session == null || !state.allows(session.role, Permission.usersManage)) {
      throw StateError('Only the owner can change permissions.');
    }
    state = state.withGrant(role, permission, granted);
    ref.read(_savedPolicies)[session.business.id] = state;
    ref.read(auditLogProvider).record(
      granted ? 'permission.granted' : 'permission.revoked',
      actorId: session.user.id,
      details: {'role': role.name, 'permission': permission.code},
    );
  }
}

final permissionPolicyProvider =
    NotifierProvider<PermissionPolicyController, PermissionPolicy>(
        PermissionPolicyController.new);

/// Permissions of the signed-in user (empty when signed out).
final currentPermissionsProvider = Provider<Set<Permission>>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) return const {};
  return {
    ...ref.watch(permissionPolicyProvider).forRole(session.role),
    if (session.isPlatformAdmin) Permission.platformAdmin,
  };
});
