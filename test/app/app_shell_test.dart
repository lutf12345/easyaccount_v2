import 'package:eazy_accounting/app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pumpAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: BurgerBossApp()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('desktop shows the extended sidebar with every section',
      (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('BurgerBoss'), findsOneWidget);
    for (final label in [
      'Dashboard', 'Sales', 'Products', 'Inventory', 'Expenses',
      'Accounting', 'Employees', 'Suppliers', 'Reports', 'Settings',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('tablet shows a collapsed rail without the brand name',
      (tester) async {
    await pumpAt(tester, const Size(800, 1000));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('BurgerBoss'), findsNothing);
  });

  testWidgets('phone shows bottom navigation and a More sheet',
      (tester) async {
    await pumpAt(tester, const Size(390, 800));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accounting'));
    await tester.pumpAndSettle();

    expect(find.text('Accounting is not built yet'), findsOneWidget);
  });

  testWidgets('placeholder pages show no figures', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    expect(find.text('Dashboard is not built yet'), findsOneWidget);
    expect(find.textContaining('RM'), findsNothing);
  });
}
