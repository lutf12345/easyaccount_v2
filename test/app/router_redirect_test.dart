import 'package:eazy_accounting/app/router.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final policy = PermissionPolicy.defaults();
  final owner = policy.forRole(Role.owner);
  final manager = policy.forRole(Role.manager);
  final cashier = policy.forRole(Role.cashier);

  String? go(String location, {Set<Permission>? granted}) => redirectFor(
        location: location,
        signedIn: granted != null,
        granted: granted ?? const {},
      );

  test('signed-out users are sent to sign in', () {
    expect(go('/dashboard'), loginPath);
    expect(go('/accounting'), loginPath);
    expect(go(loginPath), isNull);
  });

  test('after sign-in each role lands on its first section', () {
    expect(go(loginPath, granted: owner), '/dashboard');
    expect(go(loginPath, granted: manager), '/dashboard');
    expect(go(loginPath, granted: cashier), '/sales');
  });

  test('cashier cannot open accounting, reports or settings', () {
    for (final path in ['/dashboard', '/accounting', '/reports', '/settings', '/expenses']) {
      expect(go(path, granted: cashier), '/sales', reason: path);
    }
    expect(go('/sales', granted: cashier), isNull);
  });

  test('manager cannot open accounting or settings by default', () {
    expect(go('/accounting', granted: manager), '/dashboard');
    expect(go('/settings', granted: manager), '/dashboard');
    expect(go('/inventory', granted: manager), isNull);
    expect(go('/reports', granted: manager), isNull);
  });

  test('owner can open everything', () {
    for (final path in ['/dashboard', '/accounting', '/reports', '/settings']) {
      expect(go(path, granted: owner), isNull, reason: path);
    }
  });

  test('granting accounting to managers opens it', () {
    final granted = policy
        .withGrant(Role.manager, Permission.accountingView, true)
        .forRole(Role.manager);
    expect(go('/accounting', granted: granted), isNull);
  });
}
