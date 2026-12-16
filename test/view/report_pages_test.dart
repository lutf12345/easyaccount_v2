import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/report/report_models.dart';
import 'dart:typed_data';

import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/reports/widgets/export_pdf_button.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/view/reports/ledger_page.dart';
import 'package:upsi_accounting/app/view/reports/trial_balance_page.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/ledger_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/report/trial_balance_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import '../viewmodel/report_view_models_test.dart' show FakeReportRepository;

Future<void> _pump(WidgetTester tester, Size size, Widget page) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
    ],
    child: App(home: page),
  ));
  await tester.pumpAndSettle();
}

final _ledger = LedgerModel(
  openingBalance: 100000,
  closingBalance: 125000,
  lines: [
    LedgerLine(
      entryId: 'e1',
      entryNo: 3,
      date: DateTime(2026, 2, 1),
      description: 'Cash sale to walk-in customer',
      type: EntryType.general,
      debit: 50000,
      credit: 0,
      balance: 150000,
    ),
    LedgerLine(
      entryId: 'e2',
      entryNo: 4,
      date: DateTime(2026, 2, 3),
      description: 'Paid rent',
      type: EntryType.general,
      debit: 0,
      credit: 25000,
      balance: 125000,
    ),
  ],
);

void main() {
  for (final (name, size) in [('phone', const Size(390, 844)), ('tablet', const Size(1180, 820))]) {
    testWidgets('trial balance shows columns and agreeing totals on $name', (tester) async {
      await _pump(
        tester,
        size,
        ChangeNotifierProvider(
          create: (_) => TrialBalanceViewModel(
            companyId: 'c1',
            asOf: DateTime(2026, 12, 31),
            repository: FakeReportRepository(),
          ),
          child: const TrialBalancePage(),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Account 1000'), findsOneWidget);
      expect(find.text('10,800.00'), findsOneWidget); // cash, debit column
      expect(find.text('13,500.00'), findsNWidgets(2)); // both totals
      expect(find.text('Totals agree'), findsOneWidget);
    });

    testWidgets('ledger shows b/f, running balances and c/d on $name', (tester) async {
      await _pump(
        tester,
        size,
        ChangeNotifierProvider(
          create: (_) => LedgerViewModel(
            companyId: 'c1',
            fiscalYearStartMonth: 1,
            accountId: '1',
            today: DateTime(2026, 2, 28),
            accountRepository: FakeAccountRepository(),
            reportRepository: FakeReportRepository()..ledgerResult = MyResponse.complete(_ledger),
          ),
          child: const LedgerPage(),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('1000  Cash in Hand'), findsWidgets);
      expect(find.text('Balance b/f'), findsOneWidget);
      expect(find.text('1,000.00 Dr'), findsOneWidget);
      expect(find.text('1,500.00 Dr'), findsOneWidget);
      expect(find.text('1,250.00 Dr'), findsNWidgets(2)); // after last line, and c/d
      expect(find.text('Balance c/d'), findsOneWidget);
    });
  }

  testWidgets('ledger without an account asks for one', (tester) async {
    await _pump(
      tester,
      const Size(390, 844),
      ChangeNotifierProvider(
        create: (_) => LedgerViewModel(
          companyId: 'c1',
          fiscalYearStartMonth: 1,
          accountRepository: FakeAccountRepository(),
          reportRepository: FakeReportRepository(),
        ),
        child: const LedgerPage(),
      ),
    );
    expect(find.text('Choose an account to see its ledger.'), findsOneWidget);
  });

  testWidgets('export PDF hands the trial balance to the share sheet', (tester) async {
    final shared = <(int, String)>[];
    final original = ExportPdfButton.share;
    ExportPdfButton.share = (Uint8List bytes, String name) async => shared.add((bytes.length, name));
    addTearDown(() => ExportPdfButton.share = original);

    await _pump(
      tester,
      const Size(390, 844),
      ChangeNotifierProvider(
        create: (_) => TrialBalanceViewModel(
          companyId: 'c1',
          asOf: DateTime(2026, 12, 31),
          repository: FakeReportRepository(),
        ),
        child: const TrialBalancePage(),
      ),
    );

    // Real PDF work (font loading, layout) runs outside the fake clock.
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Export PDF'));
      for (var i = 0; i < 50 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();

    expect(shared, hasLength(1));
    expect(shared.single.$2, 'Trial Balance 2026-12-31.pdf');
    expect(shared.single.$1, greaterThan(1000));
    expect(tester.takeException(), isNull);
  });
}
