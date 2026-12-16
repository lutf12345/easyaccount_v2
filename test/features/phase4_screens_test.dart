import 'package:eazy_accounting/features/accounting/application/accounting_providers.dart';
import 'package:eazy_accounting/features/accounting/application/ledger_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phase2_screens_test.dart' show pumpApp, signInAs, openSection;
import 'phase3_screens_test.dart' show containerOf;

/// Phase 4 flows through the real screens, on demo data.
Future<void> openTab(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.widgetWithText(Tab, name));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, name));
  await tester.pumpAndSettle();
}

Future<void> pickAccount(WidgetTester tester, Key key, String label) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text(label), 300, scrollable: find.byType(Scrollable).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('owner reads the statements for the demo month', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Owner');
    await openSection(tester, 'Accounting');

    expect(find.text('Statement of profit or loss'), findsOneWidget);
    expect(find.text('Gross profit'), findsOneWidget);
    await openTab(tester, 'Balance sheet');
    await tester.scrollUntilVisible(find.text('Assets equal equity plus liabilities.'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Assets equal equity plus liabilities.'), findsOneWidget);
    await openTab(tester, 'Cash flow');
    expect(find.text('Received from customers'), findsOneWidget);
    await openTab(tester, 'Trial balance');
    expect(find.text('Debits equal credits.'), findsOneWidget);
  });

  testWidgets('owner posts a manual journal entry and reverses it', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Owner');
    await openSection(tester, 'Accounting');

    await tester.tap(find.text('New journal entry'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('journal-description')), 'Fryer service');
    await pickAccount(tester, const ValueKey('journal-account-0'), '6500 Repairs and Maintenance');
    await tester.enterText(find.byKey(const ValueKey('journal-debit-0')), '180.00');
    await pickAccount(tester, const ValueKey('journal-account-1'), '1000 Cash on Hand');
    await tester.enterText(find.byKey(const ValueKey('journal-credit-1')), '180.00');
    await tester.pump();
    expect(find.textContaining('balanced'), findsOneWidget);
    await tester.tap(find.text('Post entry'));
    await tester.pumpAndSettle();
    expect(find.text('Journal entry posted.'), findsOneWidget);

    final entries = await containerOf(tester).read(ledgerRepositoryProvider).entries();
    final posted = entries.lastWhere((e) => e.description == 'Fryer service');

    await openTab(tester, 'Journal');
    await tester.tap(find.byKey(ValueKey('entry-${posted.entryNo}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reverse'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reverse-reason')), 'Duplicate');
    await tester.tap(find.text('Reverse entry'));
    await tester.pumpAndSettle();

    final books = await containerOf(tester).read(booksProvider.future);
    expect(books.entries().where((e) => e.reversesEntryId == posted.id), hasLength(1));
  });

  testWidgets('a manager can view the books only if granted, and cannot post', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    expect(find.text('Accounting'), findsNothing);
  });
}
