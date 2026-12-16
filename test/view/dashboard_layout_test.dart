import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/dashboard/user_dashboard_page.dart';
import 'package:upsi_accounting/app/view/dashboard/widgets/recent_entry_tile.dart';
import 'package:upsi_accounting/app/view/dashboard/widgets/summary_card.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/dashboard/dashboard_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/inventory_view_models_test.dart' show FakeInventoryRepository;
import '../viewmodel/journal_view_models_test.dart' show FakeJournalRepository, entry;
import '../viewmodel/report_view_models_test.dart' show FakeReportRepository;

Future<void> _pumpAt(WidgetTester tester, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final journal = FakeJournalRepository()
    ..pageOne = [
      entry('1', no: 2, date: DateTime(2026, 11, 3)),
      entry('2', no: 1, date: DateTime(2026, 11, 2)),
    ];

  final company = CompanyViewModel(
    repository: FakeCompanyRepository()
      ..membership = MyResponse.complete(const MembershipModel(
        company: CompanyModel(id: 'c1', name: 'Kedai Ali'),
        role: MemberRole.owner,
      )),
  );
  await company.load();

  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: company),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
      ChangeNotifierProvider(
        create: (_) => DashboardViewModel(
          companyId: () => 'c1',
          reportRepository: FakeReportRepository(),
          journalRepository: journal,
          inventoryRepository: FakeInventoryRepository(),
        ),
      ),
    ],
    child: const App(home: UserDashboardPage()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  // Note: AppSizer values are static and freeze on first access, so every
  // case here renders with the scale of the first one (phone).
  const sizes = {
    'phone': Size(390, 844),
    'tablet portrait': Size(820, 1180),
    'tablet landscape': Size(1180, 820),
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('dashboard lays out without overflow on $name', (tester) async {
      await _pumpAt(tester, size);
      expect(tester.takeException(), isNull);
      expect(find.text('Kedai Ali'), findsOneWidget); // shop name in the app bar
      expect(find.byType(SummaryCard), findsNWidgets(2));
      expect(find.text('Money you have now'), findsOneWidget);
      expect(find.text('Sales today'), findsOneWidget);
      expect(find.text('This month'), findsOneWidget);
      expect(find.text('Owner put money in'), findsOneWidget);
      // Lazily built: on a phone the second tile is below the fold.
      await tester.scrollUntilVisible(find.text('Journal entry · Nov 2, 2026 · JE-0001'), 200,
          scrollable: find.byType(Scrollable).last);
      expect(find.byType(RecentEntryTile), findsNWidgets(2));
    });
  }

  testWidgets('tablet portrait puts money and today side by side', (tester) async {
    await _pumpAt(tester, const Size(820, 1180));
    final xs = tester.widgetList(find.byType(SummaryCard)).map((w) => tester.getTopLeft(find.byWidget(w)).dx).toSet();
    expect(xs, hasLength(2));
  });

  testWidgets('tapping an activity shows its accounting entry', (tester) async {
    await _pumpAt(tester, const Size(390, 844));
    final tile = find.text('Journal entry · Nov 3, 2026 · JE-0002');
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).last);
    // scrollUntilVisible can stop with the tile just past the screen edge.
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Accounting entry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet landscape uses two panes', (tester) async {
    await _pumpAt(tester, const Size(1180, 820));
    final card = tester.getTopLeft(find.byType(SummaryCard).first);
    final header = tester.getTopLeft(find.text('Recent journal entries'));
    expect(header.dx, greaterThan(card.dx + 200));
  });
}
