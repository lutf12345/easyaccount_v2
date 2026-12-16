import 'dart:convert';
import 'dart:typed_data';

import 'package:eazy_accounting/app/app.dart';
import 'package:eazy_accounting/core/clock.dart';
import 'package:eazy_accounting/features/reports/application/report_export.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phase2_screens_test.dart' show openSection, signInAs;

class FakeOutput implements ReportOutput {
  final saved = <String, Uint8List>{};
  var printed = 0;

  @override
  Future<bool> save(String fileName, String mimeType, Uint8List bytes) async {
    saved[fileName] = bytes;
    return true;
  }

  @override
  Future<bool> printPdf(String name, Uint8List bytes) async {
    printed++;
    return true;
  }
}

/// Phase 6 flows through the real screens, on demo data.
void main() {
  Future<FakeOutput> pump(WidgetTester tester, {Size size = const Size(1400, 1000)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final output = FakeOutput();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 13, 12)),
        reportOutputProvider.overrideWithValue(output),
      ],
      child: const EazyAccountingApp(),
    ));
    await tester.pumpAndSettle();
    return output;
  }

  Future<void> choose(WidgetTester tester, String report) async {
    final item = find.descendant(of: find.byKey(const ValueKey('report-menu')), matching: find.text(report));
    await tester.scrollUntilVisible(item, 150,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey('report-menu')), matching: find.byType(Scrollable)));
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  testWidgets('owner reads, filters and exports reports and checks the books', (tester) async {
    final output = await pump(tester);
    await signInAs(tester, 'Owner');
    await openSection(tester, 'Reports');
    expect(find.text('Net sales'), findsOneWidget);

    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();
    final csv = utf8.decode(output.saved['daily-sales-1-dec-2026-to-13-dec-2026.csv']!);
    expect(csv, contains('Money taken'));
    await tester.pump(const Duration(seconds: 5)); // let the message go
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('report-range')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last month'));
    await tester.pumpAndSettle();
    expect(find.text('1 Nov 2026 – 30 Nov 2026'), findsOneWidget);
    expect(find.text('Nothing to report'), findsOneWidget);

    await choose(tester, 'Trial balance');
    await choose(tester, 'Books health');
    expect(find.text('All 7 checks pass on everything posted so far.'), findsOneWidget);
  });

  testWidgets('manager sees operational reports only', (tester) async {
    await pump(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Reports');
    await choose(tester, 'Inventory valuation');
    expect(find.text('Average cost'), findsOneWidget);
    await choose(tester, 'Customer payments');
    expect(find.text('Trial balance'), findsNothing);
    expect(find.text('Books health'), findsNothing);
  });

  testWidgets('reports work on a phone', (tester) async {
    await pump(tester, size: const Size(390, 800));
    await signInAs(tester, 'Owner');
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Reports'));
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('report-picker')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard shows the charts and quick actions', (tester) async {
    await pump(tester);
    await signInAs(tester, 'Owner');
    expect(find.text('New sale'), findsOneWidget);
    final list = find.byType(Scrollable).last;
    for (final k in ['chart-revenue', 'chart-profit', 'chart-expenses', 'chart-products']) {
      await tester.scrollUntilVisible(find.byKey(ValueKey(k)), 200, scrollable: list);
    }
    expect(tester.takeException(), isNull);
  });
}
