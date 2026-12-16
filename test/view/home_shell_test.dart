import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/config/app_config.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/home/home_shell.dart';
import 'package:upsi_accounting/app/viewmodel/accounts/chart_of_accounts_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/admin/account_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/dashboard/dashboard_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/journal/journal_view_model.dart';

import '../viewmodel/admin_view_models_test.dart' show FakeAdminRepository;
import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import '../viewmodel/inventory_view_models_test.dart' show FakeInventoryRepository;
import '../viewmodel/journal_view_models_test.dart' show FakeJournalRepository;
import '../viewmodel/report_view_models_test.dart' show FakeReportRepository;

Future<void> _pump(WidgetTester tester, Size size, {MemberRole role = MemberRole.owner}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final company = CompanyViewModel(
    repository: FakeCompanyRepository()
      ..membership = MyResponse.complete(MembershipModel(
        company: const CompanyModel(id: 'c1', name: 'Kedai Ali', registrationNo: '202601000001'),
        role: role,
      )),
  );
  await company.load();

  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AccountViewModel(repository: FakeAdminRepository())),
      ChangeNotifierProvider.value(value: company),
      ChangeNotifierProvider(
        create: (_) => DashboardViewModel(
          companyId: () => 'c1',
          reportRepository: FakeReportRepository(),
          journalRepository: FakeJournalRepository(),
          inventoryRepository: FakeInventoryRepository(),
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => ChartOfAccountsViewModel(companyId: () => 'c1', repository: FakeAccountRepository()),
      ),
      ChangeNotifierProvider(
        create: (_) => JournalViewModel(companyId: () => 'c1', repository: FakeJournalRepository()),
      ),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: const App(home: HomeShell()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone uses bottom navigation and every tab renders', (tester) async {
    await _pump(tester, const Size(390, 844));
    expect(find.byType(BottomNavigationBar), findsOneWidget);

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Money you have now'), findsOneWidget);

    // Tab label; the tab itself loads on first visit. Hidden while Stock is off.
    expect(find.text('Stock'), AppConfig.stockEnabled ? findsOneWidget : findsNothing);
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Shop reports'), findsOneWidget);
    expect(find.text('General Ledger'), findsOneWidget);
    expect(find.text('Trial Balance'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Payment methods'), findsOneWidget);
    expect(find.text('Menu'), findsOneWidget);

    await tester.tap(find.text('Books'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chart of Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('Add account'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('People'), findsOneWidget); // owner
    expect(find.text('Audit log'), findsOneWidget);
    await tester.ensureVisible(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Kedai Ali'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet uses a navigation rail', (tester) async {
    await _pump(tester, const Size(1180, 820));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening a screen from a tab does not clash floating button heroes', (tester) async {
    await _pump(tester, const Size(390, 844));
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Books'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('General Journal'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New entry'));
    await tester.pumpAndSettle();

    // The journal is pushed over the shell's IndexedStack.
    expect(tester.takeException(), isNull);
    expect(find.text('New journal entry'), findsOneWidget);
  });

  testWidgets('tabs follow the role', (tester) async {
    await _pump(tester, const Size(390, 844), role: MemberRole.inventoryStaff);
    if (AppConfig.stockEnabled) {
      final labels = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).items.map((i) => i.label);
      expect(labels, ['Stock', 'More']);
    } else {
      // Only More is left, and a navigation bar needs two items: shown bare.
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.text('Profile'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a viewer gets the read-only tabs and no quick actions', (tester) async {
    await _pump(tester, const Size(390, 844), role: MemberRole.viewer);
    final labels = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).items.map((i) => i.label);
    expect(labels, ['Home', 'Spend', if (AppConfig.stockEnabled) 'Stock', 'More']);
    expect(find.text('Owner put money in'), findsNothing); // viewers get no quick actions
  });
}
