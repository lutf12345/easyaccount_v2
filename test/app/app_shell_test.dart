import 'package:eazy_accounting/app/app.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pumpAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 13, 12)),
    ],
    child: const EazyAccountingApp(),
  ));
  await tester.pumpAndSettle();
}

Future<void> signInAs(WidgetTester tester, String role) async {
  await tester.tap(find.text('Continue as $role'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts on the sign-in screen in demo mode', (tester) async {
    await pumpAt(tester, const Size(1400, 900));
    expect(find.textContaining('Demo mode'), findsOneWidget);
    expect(find.text('Continue as Owner'), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('owner on desktop sees every section and the dashboard',
      (tester) async {
    await pumpAt(tester, const Size(1400, 900));
    await signInAs(tester, 'Owner');

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('eazyAccounting'), findsOneWidget);
    for (final label in [
      'Sales', 'Products', 'Inventory', 'Expenses', 'Accounting',
      'Suppliers', 'Customers', 'Reports', 'Settings',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    // Demo ledger: RM 4,500 rent is this month's only operating expense.
    await tester.scrollUntilVisible(find.text('Monthly expenses'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Monthly expenses'), findsOneWidget);
    expect(find.text('RM 4,500.00'), findsOneWidget);
  });

  testWidgets('manager does not see Accounting or Settings', (tester) async {
    await pumpAt(tester, const Size(1400, 900));
    await signInAs(tester, 'Manager');

    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Accounting'), findsNothing);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('cashier on a phone only gets the sales section',
      (tester) async {
    await pumpAt(tester, const Size(390, 800));
    await signInAs(tester, 'Cashier');

    expect(find.text('Register'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Dashboard'), findsNothing);
  });

  testWidgets('owner on a phone reaches Accounting through More',
      (tester) async {
    await pumpAt(tester, const Size(390, 800));
    await signInAs(tester, 'Owner');

    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accounting'));
    await tester.pumpAndSettle();
    expect(find.text('Statement of profit or loss'), findsOneWidget);
  });

  testWidgets('tablet shows a collapsed rail without the brand name',
      (tester) async {
    await pumpAt(tester, const Size(800, 1000));
    await signInAs(tester, 'Owner');
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('eazyAccounting'), findsNothing);
  });

  testWidgets('owner removes a manager permission and the manager loses it',
      (tester) async {
    await pumpAt(tester, const Size(1400, 900));
    await signInAs(tester, 'Owner');
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    final box = find.byKey(const ValueKey('perm-manager-inventory.manage'));
    expect(box, findsOneWidget);
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    await tester.tap(box);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await signInAs(tester, 'Manager');

    expect(find.text('Inventory'), findsNothing);
    expect(find.text('Sales'), findsOneWidget);
  });
}
