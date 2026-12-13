import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../clock.dart';

class AuditEvent {
  const AuditEvent({
    required this.at,
    required this.actorId,
    required this.action,
    this.recordId,
    this.details = const {},
  });

  final DateTime at;
  final String? actorId;

  /// e.g. `journal.posted`, `journal.reversed`, `permission.granted`.
  final String action;
  final String? recordId;
  final Map<String, Object?> details;
}

/// Append-only audit trail. There is deliberately no update or delete.
/// The database version is the `audit_logs` table, filled by triggers.
abstract interface class AuditLog {
  void record(String action,
      {String? actorId, String? recordId, Map<String, Object?> details});

  List<AuditEvent> get events;
}

class InMemoryAuditLog implements AuditLog {
  InMemoryAuditLog({Clock? clock}) : _clock = clock ?? DateTime.now;

  final Clock _clock;
  final _events = <AuditEvent>[];

  @override
  void record(String action,
      {String? actorId, String? recordId, Map<String, Object?> details = const {}}) {
    _events.add(AuditEvent(
      at: _clock(),
      actorId: actorId,
      action: action,
      recordId: recordId,
      details: Map.unmodifiable(details),
    ));
  }

  @override
  List<AuditEvent> get events => List.unmodifiable(_events);
}

final auditLogProvider =
    Provider<AuditLog>((ref) => InMemoryAuditLog(clock: ref.watch(clockProvider)));
