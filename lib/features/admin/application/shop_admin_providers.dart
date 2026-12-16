import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../domain/shop_registration.dart';
import 'shop_admin.dart';

/// Demo store for now. A Supabase version replaces it when the database is
/// connected.
final demoShopAdminProvider = Provider<DemoShopAdmin>((ref) =>
    DemoShopAdmin(audit: ref.watch(auditLogProvider), clock: ref.watch(clockProvider)));

final shopAdminProvider = Provider<ShopAdmin>((ref) => ref.watch(demoShopAdminProvider));

/// For the admin page. Invalidate after a change.
final shopRegistrationsProvider =
    FutureProvider.autoDispose<List<ShopRegistration>>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return const [];
  return ref.watch(shopAdminProvider).list(session);
});
