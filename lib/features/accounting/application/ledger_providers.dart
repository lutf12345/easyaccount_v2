import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../data/demo_ledger_seed.dart';
import '../data/in_memory_ledger_repository.dart';
import '../domain/ledger_repository.dart';

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  final clock = ref.watch(clockProvider);
  final ledger = InMemoryLedgerRepository(
    audit: ref.watch(auditLogProvider),
    clock: clock,
  );
  if (ref.watch(authRepositoryProvider).isDemo) {
    seedDemoLedger(ledger, today: clock());
  }
  return ledger;
});
