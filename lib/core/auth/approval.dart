import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'permissions.dart';
import 'session.dart';

class NotAuthorisedException implements Exception {
  const NotAuthorisedException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A user's approval PIN, stored only as a hash salted with their user id.
/// Demo mode only. The database keeps bcrypt hashes in `approval_pins`
/// (no client can read them) and issues one-use approvals; see
/// `request_approval` in the Phase 2 migration.
class ApproverCredential {
  const ApproverCredential({
    required this.userId,
    required this.role,
    required this.pinHash,
  });

  factory ApproverCredential.fromPin(
          {required String userId, required Role role, required String pin}) =>
      ApproverCredential(userId: userId, role: role, pinHash: hashPin(userId, pin));

  final String userId;
  final Role role;
  final String pinHash;

  static String hashPin(String userId, String pin) =>
      sha256.convert(utf8.encode('$userId:$pin')).toString();
}

/// Decides whether a sensitive action (void, refund) may go ahead, either
/// because the signed-in user holds the permission or because someone who
/// holds it enters their PIN on the device.
class ApprovalService {
  ApprovalService({
    required List<ApproverCredential> approvers,
    required PermissionPolicy Function() policy,
    DateTime Function()? clock,
  })  : _approvers = approvers,
        _policy = policy,
        _clock = clock ?? DateTime.now;

  /// Wrong PINs allowed per user within [lockout] before approvals lock.
  static const maxFailures = 5;
  static const lockout = Duration(minutes: 15);

  final List<ApproverCredential> _approvers;
  final PermissionPolicy Function() _policy;
  final DateTime Function() _clock;
  final _failures = <String, List<DateTime>>{};

  /// Returns the id of the user who authorised the action.
  String authorise({
    required AppSession actor,
    required Permission permission,
    String? approverPin,
  }) {
    final policy = _policy();
    if (policy.allows(actor.role, permission)) return actor.user.id;

    final pin = approverPin?.trim() ?? '';
    if (pin.isEmpty) {
      throw NotAuthorisedException(
          'A manager or the owner must approve this (${permission.description}).');
    }
    final now = _clock();
    final recent = (_failures[actor.user.id] ?? const <DateTime>[])
        .where((t) => now.difference(t) < lockout)
        .toList();
    if (recent.length >= maxFailures) {
      throw const NotAuthorisedException(
          'Too many wrong PINs. Try again in 15 minutes.');
    }
    for (final a in _approvers) {
      if (a.pinHash == ApproverCredential.hashPin(a.userId, pin) &&
          policy.allows(a.role, permission)) {
        return a.userId;
      }
    }
    _failures[actor.user.id] = [...recent, now];
    throw const NotAuthorisedException('That approval PIN is not valid for this action.');
  }
}
