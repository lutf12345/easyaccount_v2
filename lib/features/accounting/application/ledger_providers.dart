import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../data/demo_ledger_seed.dart';
import '../data/in_memory_ledger_repository.dart';
import '../domain/ledger_repository.dart';

/// The books of one shop.
final ledgerRepositoryOf = Provider.family<LedgerRepository, String>((ref, shop) {
  final clock = ref.watch(clockProvider);
  final ledger = InMemoryLedgerRepository(
    audit: ref.watch(auditLogProvider),
    clock: clock,
  );
  if (ref.watch(authRepositoryProvider).isDemo && shop == DemoAuthRepository.demoBusiness.id) {
    seedDemoLedger(ledger, today: clock());
  }
  return ledger;
});

/// The books of the signed-in user's shop.
final ledgerRepositoryProvider = Provider.autoDispose<LedgerRepository>(
    (ref) => ref.watch(ledgerRepositoryOf(ref.watch(currentShopIdProvider))));
