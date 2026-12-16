import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/company/company_setup_page.dart';
import 'package:upsi_accounting/app/view/journal/guided_entry_page.dart';
import 'package:upsi_accounting/app/view/team/audit_log_page.dart';
import 'package:upsi_accounting/app/view/team/members_page.dart';
import 'package:upsi_accounting/app/viewmodel/admin/account_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/journal/guided_entry_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/team/audit_log_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/team/members_view_model.dart';

import '../viewmodel/admin_view_models_test.dart' show FakeAdminRepository;
import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import '../viewmodel/journal_view_models_test.dart' show FakeJournalRepository;
import '../viewmodel/team_view_models_test.dart' show FakeTeamRepository, JoiningCompanyRepository, guidedChart;

Future<CompanyViewModel> _pump(WidgetTester tester, Widget home, {CompanyViewModel? company}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = company ??
      CompanyViewModel(
        repository: FakeCompanyRepository()
          ..membership = MyResponse.complete(const MembershipModel(
            company: CompanyModel(id: 'c1', name: 'Kedai Ali'),
            role: MemberRole.owner,
          )),
      );
  await c.load();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AccountViewModel(repository: FakeAdminRepository())),
      ChangeNotifierProvider.value(value: c),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: App(home: home),
  ));
  await tester.pumpAndSettle();
  return c;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('people: roles listed, invite shows a code', (tester) async {
    final repo = FakeTeamRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => MembersViewModel(companyId: 'c1', myUserId: 'u1', repository: repo),
        child: const MembersPage(),
      ),
    );
    expect(find.text('owner@shop.my (you)'), findsOneWidget);
    expect(find.textContaining('Cashier · Rings up sales only'), findsOneWidget);
    await _tap(tester, find.text('Invite someone'));
    await _tap(tester, find.text('Inventory staff'));
    expect(find.text('ABCD2345'), findsNWidgets(2)); // the dialog, and the open codes list behind it
    expect(repo.lastInviteRole, MemberRole.inventoryStaff);
    expect(tester.takeException(), isNull);
  });

  testWidgets('audit log lists what changed and who did it', (tester) async {
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => AuditLogViewModel(companyId: 'c1', repository: FakeTeamRepository()),
        child: const AuditLogPage(),
      ),
    );
    expect(find.text('Price changed: Fries'), findsOneWidget);
    expect(find.textContaining('RM 4.00 → RM 4.50'), findsOneWidget);
    expect(find.textContaining('by mgr@shop.my'), findsOneWidget);
  });

  testWidgets('guided entry: buy equipment posts', (tester) async {
    final journal = FakeJournalRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => GuidedEntryViewModel(
          companyId: 'c1',
          template: GuidedTemplate.buyEquipment,
          accountRepository: FakeAccountRepository()..list = MyResponse.complete(guidedChart),
          journalRepository: journal,
        ),
        child: const GuidedEntryPage(),
      ),
    );
    expect(find.text('Buy equipment'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '3000');
    await tester.pumpAndSettle();
    expect(find.text('3,000.00'), findsNWidgets(2)); // the entry preview
    await _tap(tester, find.text('Post'));
    expect(journal.lastDraft?.lines.first.accountId, 'kit');
    expect(tester.takeException(), isNull);
  });

  testWidgets('setup offers joining a shop with a code', (tester) async {
    final repo = JoiningCompanyRepository();
    final company = CompanyViewModel(repository: repo);
    await _pump(tester, const CompanySetupPage(), company: company);
    expect(find.text('Join a shop'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'abcd2345');
    await _tap(tester, find.text('Join'));
    expect(repo.lastCode, 'abcd2345');
    expect(company.state.role, MemberRole.cashier);
    expect(tester.takeException(), isNull);
  });
}
