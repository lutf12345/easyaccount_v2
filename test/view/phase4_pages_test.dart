import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/reports/financial_statements_page.dart';
import 'package:upsi_accounting/app/view/reports/worksheet_page.dart';
import 'package:upsi_accounting/app/view/reports/year_end_closing_page.dart';
import 'package:upsi_accounting/app/view/widgets/alert_dialog.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/period_report_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/year_end_closing_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/period_and_closing_view_models_test.dart' show FakeEquityAccounts, fy2026, scenarioRepo;

Future<void> _pump(WidgetTester tester, Size size, Widget page, {MemberRole role = MemberRole.owner}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final company = CompanyViewModel(
    repository: FakeCompanyRepository()
      ..membership = MyResponse.complete(MembershipModel(
        company: const CompanyModel(id: 'c1', name: 'Kedai Ali'),
        role: role,
      )),
  );
  await company.load();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: company),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: App(home: page),
  ));
  await tester.pumpAndSettle();
}

Widget _period(Widget page) => ChangeNotifierProvider(
      create: (_) => PeriodReportViewModel(
        companyId: 'c1',
        fiscalYearStartMonth: 1,
        today: DateTime(2026, 12, 31),
        repository: scenarioRepo()..fiscalYears = [fy2026],
      ),
      child: page,
    );

void main() {
  for (final (name, size) in [('phone', const Size(390, 844)), ('tablet', const Size(1180, 820))]) {
    testWidgets('worksheet renders all columns and agrees on $name', (tester) async {
      await _pump(tester, size, _period(const WorksheetPage()));

      expect(tester.takeException(), isNull);
      expect(find.text('Adjusted trial balance'), findsOneWidget);
      expect(find.text('13,000.00'), findsNWidgets(2)); // trial balance totals
      expect(find.text('400.00'), findsNWidgets(2)); // adjustment totals
      expect(find.text('1,200.00'), findsWidgets); // rent, and net profit
      expect(find.text('All columns agree'), findsOneWidget);
    });

    testWidgets('financial statements on $name', (tester) async {
      await _pump(tester, size, _period(const FinancialStatementsPage()));

      expect(tester.takeException(), isNull);
      expect(find.text('Profit for the period'), findsOneWidget);
      expect(find.text('Gross profit'), findsOneWidget);
      expect(find.text('(200.00)'), findsOneWidget); // sales returns, contra revenue

      await tester.ensureVisible(find.text('Statement of Changes in Equity')); // tabs scroll on phones
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statement of Changes in Equity'));
      await tester.pumpAndSettle();
      expect(find.text('Capital at end of period'), findsOneWidget);
      expect(find.text('10,400.00'), findsOneWidget);

      await tester.ensureVisible(find.text('Statement of Financial Position')); // tabs scroll on phones
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statement of Financial Position'));
      await tester.pumpAndSettle();
      // Accumulated depreciation, and the non-current total it makes.
      expect(find.text('(100.00)'), findsNWidgets(2));
      expect(find.text('Total non-current assets'), findsOneWidget);
      expect(find.text('Closing equity'), findsOneWidget);
      expect(find.text('Assets = Liabilities + Equity'), findsOneWidget);

      await tester.ensureVisible(find.text('Statement of Cash Flows'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statement of Cash Flows'));
      await tester.pumpAndSettle();
      expect(find.text('Cash flows from operating activities'), findsOneWidget);
      expect(find.text('Agrees with the cash balance in the ledger'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('year-end closing previews, confirms and shows the post-closing link', (tester) async {
    await _pump(
      tester,
      const Size(390, 844),
      ChangeNotifierProvider(
        create: (_) => YearEndClosingViewModel(
          companyId: 'c1',
          reportRepository: scenarioRepo()..fiscalYears = [fy2026],
          accountRepository: FakeEquityAccounts(),
        ),
        child: const YearEndClosingPage(),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Close Income Summary to Capital'), findsOneWidget);
    expect(find.text('10,400.00'), findsOneWidget); // capital after closing

    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Close financial year'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Close financial year'));
    await tester.pumpAndSettle();
    expect(find.text('Close this financial year?'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AppAlertDialog), matching: find.text('Close financial year')));
    await tester.pumpAndSettle();

    expect(find.text('View post-closing trial balance'), findsOneWidget);
    expect(find.text('No open financial year with posted entries.'), findsOneWidget);
  });

  testWidgets('viewers cannot close the year', (tester) async {
    await _pump(
      tester,
      const Size(390, 844),
      ChangeNotifierProvider(
        create: (_) => YearEndClosingViewModel(
          companyId: 'c1',
          reportRepository: scenarioRepo()..fiscalYears = [fy2026],
          accountRepository: FakeEquityAccounts(),
        ),
        child: const YearEndClosingPage(),
      ),
      role: MemberRole.viewer,
    );
    expect(find.widgetWithText(ElevatedButton, 'Close financial year'), findsNothing);
    await tester.ensureVisible(find.text('You have view-only access.'));
    expect(find.text('You have view-only access.'), findsOneWidget);
  });
}
