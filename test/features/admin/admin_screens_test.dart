import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phase2_screens_test.dart' show openSection, pumpApp, signInAs, signOut;

/// Registering and approving a shop through the real screens, on demo data.
void main() {
  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> fillShop(WidgetTester tester) async {
    for (final (k, v) in [
      ('ownerName', 'Tan Mei'),
      ('email', 'mei@kopi.test'),
      ('phone', '012-345 6789'),
      ('shopName', 'Kopi Mei'),
    ]) {
      await tester.enterText(find.byKey(ValueKey('shop-$k')), v);
    }
    await tapKey(tester, 'shop-submit');
  }

  Future<void> clearMessage(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('a new user registers, the admin approves, the shop opens empty', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'register-shop');
    await tapKey(tester, 'shop-submit');
    expect(find.text('Enter the shop name.'), findsOneWidget);
    await fillShop(tester);
    await clearMessage(tester);

    await tapKey(tester, 'shop-account-mei@kopi.test');
    expect(find.text('This account is still waiting for approval.'), findsOneWidget);
    await clearMessage(tester);

    await signInAs(tester, 'Owner');
    await openSection(tester, 'Admin');
    expect(find.text('Waiting for approval (1)'), findsOneWidget);
    await tapKey(tester, 'approve-mei@kopi.test');
    expect(find.text('Waiting for approval (0)'), findsOneWidget);
    await clearMessage(tester);
    await signOut(tester);

    await tapKey(tester, 'shop-account-mei@kopi.test');
    expect(find.text('Admin'), findsNothing);
    await openSection(tester, 'Products');
    expect(find.text('No categories yet'), findsOneWidget);
    for (final s in ['Sales', 'Inventory', 'Expenses', 'Accounting', 'Suppliers', 'Customers', 'Reports', 'Settings', 'Dashboard']) {
      await openSection(tester, s);
      expect(tester.takeException(), isNull, reason: s);
    }
    await signOut(tester);

    await signInAs(tester, 'Owner');
    await openSection(tester, 'Products');
    expect(find.text('Classic Smash'), findsOneWidget);
  });

  testWidgets('the admin registers, suspends and restores a shop on a phone', (tester) async {
    await pumpApp(tester, size: const Size(390, 800));
    await signInAs(tester, 'Owner');
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Admin'));
    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();

    await tapKey(tester, 'admin-register');
    await fillShop(tester);
    await clearMessage(tester);
    await tapKey(tester, 'suspend-mei@kopi.test');
    await tapKey(tester, 'admin-reason-ok');
    expect(find.text('Give a reason.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('admin-reason')), 'Unpaid');
    await tapKey(tester, 'admin-reason-ok');
    expect(find.textContaining('Suspended since'), findsOneWidget);
    await clearMessage(tester);
    await tapKey(tester, 'restore-mei@kopi.test');
    expect(find.textContaining('Active since'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a manager does not see Admin', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    expect(find.text('Admin'), findsNothing);
  });
}
