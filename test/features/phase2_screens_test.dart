import 'package:eazy_accounting/app/app.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// End-to-end flows of Phase 2 through the real screens, on demo data.
Future<void> pumpApp(WidgetTester tester, {Size size = const Size(1400, 1000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [clockProvider.overrideWithValue(() => DateTime(2026, 12, 13, 12))],
    child: const EazyAccountingApp(),
  ));
  await tester.pumpAndSettle();
}

Future<void> signInAs(WidgetTester tester, String role) async {
  await tester.tap(find.text('Continue as $role'));
  await tester.pumpAndSettle();
}

Future<void> signOut(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Account'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign out'));
  await tester.pumpAndSettle();
}

Future<void> openSection(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationRail), matching: find.text(label)));
  await tester.pumpAndSettle();
}

Future<void> tapProduct(WidgetTester tester, String sku, {int times = 1}) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(find.byKey(ValueKey('product-$sku')));
    await tester.pump();
  }
}

/// Rings up 2 × Classic Smash (13.90) + 1 × Iced Lemon Tea (4.50) = RM 32.30
/// and pays RM 50 cash.
Future<void> cashSale(WidgetTester tester) async {
  await tapProduct(tester, 'BEEF-01', times: 2);
  await tapProduct(tester, 'BEV-01');
  await tester.tap(find.byKey(const ValueKey('charge')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('cash-received')), '50');
  await tester.pump();
  expect(find.text('Change RM 17.70'), findsOneWidget);
  await tester.tap(find.text('Complete sale'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cashier rings up a cash sale and sees the change on the receipt',
      (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Cashier');

    expect(find.text('Cart is empty'), findsOneWidget);
    await tapProduct(tester, 'BEEF-01', times: 2);
    await tapProduct(tester, 'BEV-01');
    expect(find.text('Charge RM 32.30'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('charge')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('cash-received')), '20');
    await tester.pump();
    expect(find.text('Complete sale'), findsOneWidget);
    expect(
        tester.widget<FilledButton>(find.byKey(const ValueKey('complete-sale'))).onPressed,
        isNull,
        reason: 'not enough cash');

    await tester.enterText(find.byKey(const ValueKey('cash-received')), '50');
    await tester.pump();
    await tester.tap(find.text('Complete sale'));
    await tester.pumpAndSettle();

    expect(find.text('Receipt'), findsOneWidget);
    expect(find.text('RM 17.70'), findsOneWidget); // change
    await tester.tap(find.text('New sale'));
    await tester.pumpAndSettle();
    expect(find.text('Cart is empty'), findsOneWidget);
  });

  testWidgets('cashier voids a sale only with a manager PIN', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Cashier');
    await cashSale(tester);
    await tester.tap(find.text('New sale'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sale-tile-0')));
    await tester.pumpAndSettle();
    expect(find.text('RM 32.30'), findsWidgets);

    await tester.tap(find.text('Void sale'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reason')), 'Customer changed mind');
    await tester.enterText(find.byKey(const ValueKey('approver-pin')), '9999');
    await tester.tap(find.byKey(const ValueKey('confirm-void')));
    await tester.pumpAndSettle();
    expect(find.text('That approval PIN is not valid for this action.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('approver-pin')), '2222');
    await tester.tap(find.byKey(const ValueKey('confirm-void')));
    await tester.pumpAndSettle();
    expect(find.text('Voided'), findsWidgets);
    expect(find.text('Void sale'), findsNothing);
  });

  testWidgets('manager refunds one item without a PIN', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Sales');
    await cashSale(tester);
    await tester.tap(find.text('New sale'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sale-tile-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refund'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('approver-pin')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('refund-add-2'))); // Iced Lemon Tea
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('reason')), 'Spilt drink');
    await tester.pump();
    expect(find.text('Refund RM 4.50'), findsOneWidget);
    await tester.tap(find.text('Refund RM 4.50'));
    await tester.pumpAndSettle();

    expect(find.text('Partly refunded'), findsWidgets);
    expect(find.textContaining('R-000001'), findsOneWidget);
  });

  testWidgets('manager records an expense, owner approves it, dashboard updates',
      (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Expenses');
    expect(find.text('Fryer thermostat repair'), findsOneWidget);

    await tester.tap(find.text('Record expense'));
    await tester.pumpAndSettle();
    expect(find.text('Save and approve'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('expense-name')), 'Burger boxes (500 pcs)');
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '95');
    await tester.tap(find.byKey(const ValueKey('expense-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Packaging').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Burger boxes (500 pcs)'), findsOneWidget);

    await signOut(tester);
    await signInAs(tester, 'Owner');
    expect(find.text("Today's expenses"), findsOneWidget);
    expect(find.text('RM 95.00'), findsNothing);

    await openSection(tester, 'Expenses');
    await tester.tap(find.text('Burger boxes (500 pcs)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approved'), findsWidgets);

    await openSection(tester, 'Dashboard');
    expect(find.text('RM 95.00'), findsOneWidget);
  });

  testWidgets('dashboard shows orders, items sold, best seller and a 7-day trend',
      (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Owner');
    expect(find.text("Today's orders"), findsOneWidget);
    expect(find.text('Items sold today'), findsOneWidget);
    expect(find.text('Best seller (7 days)'), findsOneWidget);
    expect(find.text('Sales, last 7 days'), findsOneWidget);
    expect(find.byKey(const ValueKey('trend-bar-6')), findsOneWidget);
  });

  testWidgets('manager adds a product and it appears at the POS', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Products');
    expect(find.text('Classic Smash'), findsOneWidget);

    await tester.tap(find.text('Add product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('product-name')), 'Mushroom Swiss');
    await tester.enterText(find.byKey(const ValueKey('product-sku')), 'beef-05');
    await tester.enterText(find.byKey(const ValueKey('product-price')), '17.90');
    await tester.tap(find.byKey(const ValueKey('product-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beef Burgers').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Mushroom Swiss'), findsOneWidget);

    await openSection(tester, 'Sales');
    expect(find.byKey(const ValueKey('product-BEEF-05')), findsOneWidget);
  });

  testWidgets('owner turns on 6% SST and the POS adds it', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Owner');
    await openSection(tester, 'Settings');
    await tester.tap(find.byKey(const ValueKey('tax-enabled')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('tax-rate')), '6');
    await tester.tap(find.text('Save tax settings'));
    await tester.pumpAndSettle();

    await openSection(tester, 'Sales');
    await tapProduct(tester, 'BEEF-01');
    // 13.90 × 6% = 0.834 → 0.83; card total 14.73.
    expect(find.text('SST 6%'), findsOneWidget);
    expect(find.text('RM 0.83'), findsOneWidget);
  });

  testWidgets('on a phone the cart opens from a bar at the bottom', (tester) async {
    await pumpApp(tester, size: const Size(400, 860));
    await signInAs(tester, 'Cashier');
    await tapProduct(tester, 'BEEF-01');
    expect(find.text('View cart (1) · RM 13.90'), findsOneWidget);
    await tester.tap(find.text('View cart (1) · RM 13.90'));
    await tester.pumpAndSettle();
    expect(find.text('Charge RM 13.90'), findsOneWidget);
  });
}
