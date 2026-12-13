import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phase2_screens_test.dart' show pumpApp, signInAs, openSection;
import 'phase3_screens_test.dart' show containerOf;

/// Phase 5 flows through the real screens, on demo data.
void main() {
  testWidgets('manager receives the demo order, records the invoice and pays it', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Suppliers');
    expect(find.text('Selayang Fresh Meats'), findsOneWidget);

    await tester.tap(find.text('Purchase orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('po-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receive goods'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set expiry date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receive into stock'));
    await tester.pumpAndSettle();
    expect(find.text('Goods received into stock.'), findsOneWidget);

    await tester.tap(find.text('Record invoice'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('invoice-ref')), 'SFM-1182');
    await tester.tap(find.text('Record invoice').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invoices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record payment'));
    await tester.pumpAndSettle();

    final purchasing = containerOf(tester).read(purchasingServiceProvider);
    expect(purchasing.payablesOwed(), Money.zero);
    expect(purchasing.invoices().single.isPaid, isTrue);
  });

  testWidgets('manager records payment for the demo catering invoice', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Customers');
    expect(find.textContaining('Owed by customers: RM 1,260.00'), findsOneWidget);
    await tester.tap(find.text('Receive payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record payment'));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(receivablesServiceProvider).receivablesOwed(), Money.zero);
    expect(find.textContaining('Owed by customers: RM 0.00'), findsOneWidget);
  });
}
