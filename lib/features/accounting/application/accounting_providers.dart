import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../domain/statements.dart';
import 'accounting_service.dart';
import 'ledger_providers.dart';

final _accountingServiceOf = Provider.family<AccountingService, String>((ref, shop) => AccountingService(
      ledger: ref.watch(ledgerRepositoryOf(shop)),
      policy: () => ref.read(permissionPolicyProvider),
      clock: ref.watch(clockProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

final accountingServiceProvider = Provider.autoDispose<AccountingService>(
    (ref) => ref.watch(_accountingServiceOf(ref.watch(currentShopIdProvider))));

/// Every posted entry and account, ready for the statements.
final booksProvider = FutureProvider.autoDispose<Books>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(accountingServiceProvider).books();
});

final lockedThroughProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(ledgerRepositoryProvider).lockedThrough();
});

/// The period the accounting screens report on: this month to date unless
/// changed.
class AccountingPeriod extends Notifier<DateTimeRange> {
  @override
  DateTimeRange build() {
    final today = dateOnly(ref.watch(clockProvider)());
    return DateTimeRange(start: DateTime(today.year, today.month, 1), end: today);
  }

  void set(DateTimeRange range) =>
      state = DateTimeRange(start: dateOnly(range.start), end: dateOnly(range.end));
}

final accountingPeriodProvider =
    NotifierProvider<AccountingPeriod, DateTimeRange>(AccountingPeriod.new);
