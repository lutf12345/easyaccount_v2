import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/accounts/chart_of_accounts_page.dart';
import 'package:upsi_accounting/app/view/accounts/widgets/account_tile.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/auth/auth_gate.dart';
import 'package:upsi_accounting/app/view/auth/login_page.dart';
import 'package:upsi_accounting/app/viewmodel/accounts/chart_of_accounts_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';

import '../helpers/finders.dart';
import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import 'package:shadcn_ui/shadcn_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  MemberRole role = MemberRole.owner,
  Size size = const Size(390, 844),
  AuthViewModel? auth,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final companyRepo = FakeCompanyRepository()
    ..membership = MyResponse.complete(MembershipModel(
      company: const CompanyModel(id: 'c1', name: 'Kedai Ali'),
      role: role,
    ));
  final company = CompanyViewModel(repository: companyRepo);
  await company.load();

  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: company),
      ChangeNotifierProvider(
        create: (_) => ChartOfAccountsViewModel(companyId: () => 'c1', repository: FakeAccountRepository()),
      ),
      ChangeNotifierProvider(create: (_) => auth ?? AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: App(home: home),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('owner sees grouped accounts, actions and the add button', (tester) async {
    await _pump(tester, home: const ChartOfAccountsPage());

    expect(tester.takeException(), isNull);
    // Plain-language group headings, formal name underneath.
    expect(find.text('Cash, stock and money owed to you'), findsOneWidget);
    expect(find.text('Assets · Current assets'), findsOneWidget);
    expect(find.text('Bills and debts due within a year'), findsOneWidget);
    expect(find.text('Running costs'), findsNothing); // only account is inactive
    expect(find.byType(AccountTile), findsNWidgets(2));
    expect(find.text('Add account'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNWidgets(2));
  });

  testWidgets('show inactive reveals deactivated accounts', (tester) async {
    await _pump(tester, home: const ChartOfAccountsPage());

    await tester.tap(find.byType(ShadSwitch));
    await tester.pumpAndSettle();

    expect(find.text('Rent Expense'), findsOneWidget);
    expect(find.text('Inactive'), findsWidgets);
  });

  testWidgets('viewer gets a read-only list', (tester) async {
    await _pump(tester, home: const ChartOfAccountsPage(), role: MemberRole.viewer);

    expect(find.text('Add account'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.text('You have view-only access.'), findsOneWidget);
  });

  testWidgets('add account opens the form and saves', (tester) async {
    await _pump(tester, home: const ChartOfAccountsPage(), size: const Size(820, 1180));

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
    expect(find.text('New account'), findsOneWidget);

    await tester.enterText(textFieldTitled('Code'), '1010');
    await tester.enterText(textFieldTitled('Account name'), 'Cash at Bank');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('New account'), findsNothing);
    expect(find.text('Cash at Bank'), findsOneWidget);
    expect(find.text('Account saved'), findsOneWidget);
  });

  testWidgets('skip login shows the retry screen instead of the login page on failure', (tester) async {
    final repo = FakeAuthRepository()..anonymousResult = MyResponse.error('Anonymous sign-ins are off');
    await _pump(tester, home: const AuthGate(), auth: AuthViewModel(repository: repo, skipLogin: true));

    expect(find.byType(LoginPage), findsNothing);
    expect(find.text('Anonymous sign-ins are off'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(repo.anonymousCalls, 2);
  });

  testWidgets('signed out shows the login page', (tester) async {
    await _pump(tester, home: const AuthGate());

    expect(find.byType(LoginPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
