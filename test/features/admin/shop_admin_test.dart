import 'dart:io';

import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/core/auth/auth_providers.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/application/ledger_providers.dart';
import 'package:eazy_accounting/features/admin/application/shop_admin_providers.dart';
import 'package:eazy_accounting/features/admin/domain/shop_registration.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ShopApplication application({String email = 'Mei@Kopi.test ', String shop = 'Kopi Mei'}) =>
    ShopApplication(ownerName: 'Tan Mei', email: email, phone: '012-345 6789', shopName: shop);

void main() {
  late ProviderContainer c;
  late AppSession admin;

  setUp(() async {
    c = ProviderContainer();
    addTearDown(c.dispose);
    admin = DemoAuthRepository().demoSessions.first;
  });

  Matcher refuses(String text) => throwsA(
      isA<RegistrationException>().having((e) => e.message, 'message', contains(text)));

  test('a new user cannot sign in until approved, then owns their shop', () async {
    final shops = c.read(demoShopAdminProvider);
    final r = await shops.request(application());
    expect(r.application.email, 'mei@kopi.test');
    expect(r.shopId, isNull);
    expect(() => shops.signIn(r.id), refuses('waiting'));
    await expectLater(shops.request(application()), refuses('already has a request'));

    final approved = await shops.approve(admin, r.id);
    final session = shops.signIn(r.id);
    expect(session.role, Role.owner);
    expect(session.business.id, approved.shopId);
    expect(session.isPlatformAdmin, isFalse);
    expect(session.business.id, isNot(admin.business.id));
    await expectLater(shops.approve(admin, r.id), refuses('Active'));
    await expectLater(shops.request(application()), refuses('already registered'));
    expect(c.read(auditLogProvider).events.map((e) => e.action),
        containsAllInOrder(['shop.requested', 'shop.approved']));
  });

  test('rejecting needs a reason and allows asking again', () async {
    final shops = c.read(demoShopAdminProvider);
    final r = await shops.request(application());
    await expectLater(shops.reject(admin, r.id, '  '), refuses('reason'));
    await shops.reject(admin, r.id, 'No SSM number');
    expect(() => shops.signIn(r.id), refuses('No SSM number'));
    await expectLater(shops.approve(admin, r.id), refuses('Rejected'));
    expect((await shops.request(application())).status, RegistrationStatus.pending);
  });

  test('suspending blocks sign-in and restoring keeps the same shop', () async {
    final shops = c.read(demoShopAdminProvider);
    final r = await shops.register(admin, application());
    expect(r.status, RegistrationStatus.approved);
    await shops.suspend(admin, r.id, 'Unpaid');
    expect(() => shops.signIn(r.id), refuses('Unpaid'));
    await shops.restore(admin, r.id);
    expect(shops.signIn(r.id).business.id, r.shopId);
  });

  test('only the platform admin decides, not other owners or staff', () async {
    final shops = c.read(demoShopAdminProvider);
    final mine = await shops.register(admin, application());
    final other = await shops.request(application(email: 'b@shop.test'));
    for (final actor in [
      shops.signIn(mine.id),
      ...DemoAuthRepository().demoSessions.skip(1),
    ]) {
      await expectLater(shops.list(actor), refuses('admin'));
      await expectLater(shops.approve(actor, other.id), refuses('admin'));
      await expectLater(shops.reject(actor, other.id, 'x'), refuses('admin'));
      await expectLater(shops.suspend(actor, mine.id, 'x'), refuses('admin'));
      await expectLater(shops.register(actor, application(email: 'c@shop.test')), refuses('admin'));
      c.read(sessionProvider.notifier).start(actor);
      expect(c.read(currentPermissionsProvider), isNot(contains(Permission.platformAdmin)));
    }
  });

  test('bad details are refused', () {
    final bad = ShopApplication(ownerName: ' ', email: 'nope', phone: 'abc', shopName: '');
    expect(bad.validate().keys, {'ownerName', 'email', 'phone', 'shopName'});
  });

  test("each shop has its own books, and switching keeps both shops' records", () async {
    final session = c.read(sessionProvider.notifier);
    session.start(admin);
    await c.read(demoDataProvider.future);
    final demoEntries = (await c.read(ledgerRepositoryProvider).entries()).length;
    final demoSuppliers = c.read(purchasingServiceProvider);
    expect(demoEntries, greaterThan(0));

    final shops = c.read(demoShopAdminProvider);
    final r = await shops.register(admin, application());
    session.start(shops.signIn(r.id));
    await c.read(demoDataProvider.future);
    expect(await c.read(ledgerRepositoryProvider).entries(), isEmpty);
    expect(await c.read(productRepositoryProvider).categories(), isEmpty);
    expect(await c.read(salesRepositoryProvider).list(), isEmpty);
    expect(c.read(purchasingServiceProvider), isNot(same(demoSuppliers)));

    // The new owner's records and settings stay in their shop.
    final expenses = c.read(expenseServiceProvider);
    await expenses.submit(
      actor: c.read(sessionProvider)!,
      approveNow: true,
      idempotencyKey: 'demo-expense-1', // the same key as in the demo shop
      input: ExpenseInput(
        name: 'Coffee beans',
        categoryId: (await expenses.categories()).first.id,
        amount: Money.parse('50.00'),
        date: DateTime.now(),
        paidFrom: ExpensePaidFrom.cash,
        supplierName: '',
        description: '',
      ),
    );
    c.read(taxSettingsProvider.notifier).update(const TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: false));
    c.read(permissionPolicyProvider.notifier).setGrant(Role.manager, Permission.accountingView, true);
    expect(await c.read(ledgerRepositoryProvider).entries(), hasLength(1));
    // The demo approval PINs do not work here.
    expect(
        () => c.read(approvalServiceProvider).authorise(
              actor: AppSession(
                  user: admin.user, business: c.read(sessionProvider)!.business, role: Role.cashier),
              permission: Permission.salesVoid,
              approverPin: '1111',
            ),
        throwsA(anything));

    session.start(admin);
    await c.read(demoDataProvider.future);
    expect(await c.read(ledgerRepositoryProvider).entries(), hasLength(demoEntries));
    expect(c.read(purchasingServiceProvider), same(demoSuppliers));
    expect(c.read(taxSettingsProvider).enabled, isFalse);
    expect(c.read(permissionPolicyProvider).allows(Role.manager, Permission.accountingView), isFalse);

    session.start(shops.signIn(r.id));
    expect(await c.read(ledgerRepositoryProvider).entries(), hasLength(1));
    expect(c.read(taxSettingsProvider).enabled, isTrue);
    expect(c.read(permissionPolicyProvider).allows(Role.manager, Permission.accountingView), isTrue);
  });

  group('migration', () {
    final sql = File('supabase/migrations/20261213001000_shop_registrations.sql').readAsStringSync();

    test('has the same statuses', () {
      final m = RegExp(r"check \(status in \(([^)]*)\)\)").firstMatch(sql)!;
      expect(RegExp(r"'(\w+)'").allMatches(m[1]!).map((x) => x[1]),
          RegistrationStatus.values.map((s) => s.name));
    });

    test('every admin function checks for the admin first', () {
      for (final f in ['register_shop', 'approve_shop', 'reject_shop', 'suspend_shop', 'restore_shop', 'decide_shop']) {
        final start = sql.indexOf('function public.$f(');
        expect(start, isNot(-1), reason: f);
        final body = sql.substring(sql.indexOf('begin', start), sql.indexOf(r'$$;', start));
        expect(body.split(';').first, contains('perform public.require_platform_admin()'), reason: f);
      }
    });
  });
}
