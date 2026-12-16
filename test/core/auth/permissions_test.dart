import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final policy = PermissionPolicy.defaults();

  test('owner has every shop permission, but not the platform admin one', () {
    expect(policy.forRole(Role.owner),
        Permission.values.toSet().difference({Permission.platformAdmin}));
  });

  test('cashier can only record sales by default', () {
    expect(policy.forRole(Role.cashier), {Permission.salesCreate});
  });

  test('manager has operations but not accounting or financial reports', () {
    final m = policy.forRole(Role.manager);
    expect(m, contains(Permission.dashboardView));
    expect(m, contains(Permission.inventoryManage));
    expect(m, isNot(contains(Permission.accountingView)));
    expect(m, isNot(contains(Permission.reportsFinancial)));
    expect(m, isNot(contains(Permission.expensesApprove)));
  });

  test('nobody but the owner gets owner-only permissions', () {
    for (final role in [Role.manager, Role.cashier]) {
      expect(policy.forRole(role).where((p) => p.ownerOnly), isEmpty);
    }
    expect(() => policy.withGrant(Role.manager, Permission.usersManage, true),
        throwsArgumentError);
    expect(
        PermissionPolicy({
          Role.manager: {Permission.settingsManage}
        }).forRole(Role.manager),
        isEmpty);
  });

  test('owner cannot be restricted', () {
    expect(() => policy.withGrant(Role.owner, Permission.salesCreate, false),
        throwsArgumentError);
  });

  test('granting and revoking returns a new policy', () {
    final granted =
        policy.withGrant(Role.manager, Permission.reportsFinancial, true);
    expect(granted.allows(Role.manager, Permission.reportsFinancial), isTrue);
    expect(policy.allows(Role.manager, Permission.reportsFinancial), isFalse);

    final revoked =
        granted.withGrant(Role.manager, Permission.reportsFinancial, false);
    expect(revoked.allows(Role.manager, Permission.reportsFinancial), isFalse);
  });

  test('permission codes are unique', () {
    final codes = Permission.values.map((p) => p.code).toList();
    expect(codes.toSet().length, codes.length);
  });
}
