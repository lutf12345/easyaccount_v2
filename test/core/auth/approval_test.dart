import 'package:eazy_accounting/core/auth/approval.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sessions = DemoAuthRepository().demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);

  late PermissionPolicy policy;
  late ApprovalService approvals;

  setUp(() {
    policy = PermissionPolicy.defaults();
    approvals = ApprovalService(
      approvers: [
        ApproverCredential.fromPin(userId: owner.user.id, role: Role.owner, pin: '1111'),
        ApproverCredential.fromPin(userId: manager.user.id, role: Role.manager, pin: '2222'),
        ApproverCredential.fromPin(userId: cashier.user.id, role: Role.cashier, pin: '3333'),
      ],
      policy: () => policy,
    );
  });

  test('a user with the permission needs no PIN', () {
    expect(approvals.authorise(actor: manager, permission: Permission.salesVoid),
        manager.user.id);
  });

  test('a cashier can proceed with a manager PIN', () {
    expect(
        approvals.authorise(
            actor: cashier, permission: Permission.salesVoid, approverPin: '2222'),
        manager.user.id);
  });

  test('the owner PIN always works', () {
    expect(
        approvals.authorise(
            actor: cashier, permission: Permission.salesRefund, approverPin: '1111'),
        owner.user.id);
  });

  test('missing or wrong PIN is refused', () {
    expect(() => approvals.authorise(actor: cashier, permission: Permission.salesVoid),
        throwsA(isA<NotAuthorisedException>()));
    expect(
        () => approvals.authorise(
            actor: cashier, permission: Permission.salesVoid, approverPin: '9999'),
        throwsA(isA<NotAuthorisedException>()));
  });

  test('a PIN of someone without the permission is refused', () {
    expect(
        () => approvals.authorise(
            actor: cashier, permission: Permission.salesVoid, approverPin: '3333'),
        throwsA(isA<NotAuthorisedException>()));
  });

  test('follows the owner\'s permission changes', () {
    policy = policy.withGrant(Role.manager, Permission.salesVoid, false);
    expect(() => approvals.authorise(actor: manager, permission: Permission.salesVoid),
        throwsA(isA<NotAuthorisedException>()));
    expect(
        () => approvals.authorise(
            actor: cashier, permission: Permission.salesVoid, approverPin: '2222'),
        throwsA(isA<NotAuthorisedException>()));
  });

  test('PINs are stored hashed, not in plain text', () {
    final c = ApproverCredential.fromPin(userId: 'u', role: Role.manager, pin: '2222');
    expect(c.pinHash, isNot(contains('2222')));
    expect(c.pinHash, hasLength(64));
  });

  test('five wrong PINs lock approvals for that user for 15 minutes', () {
    var now = DateTime(2026, 12, 13, 12);
    approvals = ApprovalService(
      approvers: [
        ApproverCredential.fromPin(userId: manager.user.id, role: Role.manager, pin: '2222'),
      ],
      policy: () => policy,
      clock: () => now,
    );
    for (var i = 0; i < 5; i++) {
      expect(
          () => approvals.authorise(
              actor: cashier, permission: Permission.salesVoid, approverPin: '9999'),
          throwsA(isA<NotAuthorisedException>()));
    }
    expect(
        () => approvals.authorise(
            actor: cashier, permission: Permission.salesVoid, approverPin: '2222'),
        throwsA(isA<NotAuthorisedException>()
            .having((e) => e.message, 'message', contains('Too many'))));

    now = now.add(const Duration(minutes: 16));
    expect(
        approvals.authorise(
            actor: cashier, permission: Permission.salesVoid, approverPin: '2222'),
        manager.user.id);
  });
}
