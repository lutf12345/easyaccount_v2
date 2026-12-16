import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/admin/admin_models.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/admin/admin_home_page.dart';
import 'package:upsi_accounting/app/view/admin/users_page.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/auth/account_gate.dart';
import 'package:upsi_accounting/app/view/company/company_setup_page.dart';
import 'package:upsi_accounting/app/viewmodel/admin/account_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/admin/users_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';

import '../viewmodel/admin_view_models_test.dart' show FakeAdminRepository;
import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import 'package:upsi_accounting/app/view/widgets/app_menu.dart';

Future<void> _pump(WidgetTester tester, Widget home, {FakeAdminRepository? admin}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AccountViewModel(repository: admin ?? FakeAdminRepository())),
      ChangeNotifierProvider(create: (_) => CompanyViewModel(repository: FakeCompanyRepository())),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: App(home: home),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pending account waits for approval, then refresh lets it in', (tester) async {
    final admin = FakeAdminRepository()..account = MyResponse.complete(const AccountModel(status: AccountStatus.pending));
    await _pump(tester, const AccountGate(), admin: admin);

    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.byType(CompanySetupPage), findsNothing);

    admin.account = MyResponse.complete(const AccountModel(status: AccountStatus.active));
    await _tap(tester, find.text('Refresh'));
    expect(find.byType(CompanySetupPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled account shows the reason and no shop', (tester) async {
    final admin = FakeAdminRepository()
      ..account = MyResponse.complete(const AccountModel(status: AccountStatus.disabled, reason: 'Left the shop'));
    await _pump(tester, const AccountGate(), admin: admin);

    expect(find.text('Account disabled'), findsOneWidget);
    expect(find.text('Reason: Left the shop'), findsOneWidget);
    expect(find.byType(CompanySetupPage), findsNothing);
    expect(find.text('Log out'), findsOneWidget);
  });

  testWidgets('a failed check offers a retry', (tester) async {
    final admin = FakeAdminRepository()..account = MyResponse.error('offline');
    await _pump(tester, const AccountGate(), admin: admin);

    expect(find.text("Couldn't check your account. Check your connection and try again."), findsOneWidget);
    admin.account = MyResponse.complete(const AccountModel(status: AccountStatus.pending));
    await _tap(tester, find.text('Retry'));
    expect(find.text('Waiting for approval'), findsOneWidget);
  });

  testWidgets('admin chooses: approve users or enter the dashboard, and can come back', (tester) async {
    final admin = FakeAdminRepository()
      ..account = MyResponse.complete(const AccountModel(status: AccountStatus.active, isAdmin: true));
    await _pump(tester, const AccountGate(), admin: admin);

    expect(find.byType(AdminHomePage), findsOneWidget);
    expect(find.text('Approve users'), findsOneWidget);
    expect(find.text('Enter dashboard'), findsOneWidget);
    expect(find.text('1 waiting'), findsOneWidget);
    expect(find.byType(CompanySetupPage), findsNothing);

    // Approve users: the Users page, then back to the menu with a fresh count.
    await _tap(tester, find.text('Approve users'));
    expect(find.byType(UsersPage), findsOneWidget);
    await _tap(tester, find.text('Approve').first);
    await _tap(tester, find.text('Approve').last);
    Navigator.of(tester.element(find.byType(UsersPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(AdminHomePage), findsOneWidget);
    expect(find.text('1 waiting'), findsNothing);

    // Enter dashboard: the normal flow (no shop yet, so setup).
    await _tap(tester, find.text('Enter dashboard'));
    expect(find.byType(CompanySetupPage), findsOneWidget);

    // The admin-menu button goes back.
    await _tap(tester, find.byTooltip('Admin menu'));
    expect(find.byType(AdminHomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-admins never see the admin menu', (tester) async {
    await _pump(tester, const AccountGate());
    expect(find.byType(AdminHomePage), findsNothing);
    expect(find.byType(CompanySetupPage), findsOneWidget);
    expect(find.byTooltip('Admin menu'), findsNothing);
  });

  testWidgets('users page: approve a pending sign-up and disable with a reason', (tester) async {
    final repo = FakeAdminRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => UsersViewModel(myUserId: 'u1', repository: repo),
        child: const UsersPage(),
      ),
    );

    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('siti@shop.my'), findsOneWidget);
    await _tap(tester, find.text('Approve').first);
    expect(find.text('Approve siti@shop.my?'), findsOneWidget);
    await _tap(tester, find.text('Approve').last);
    expect(repo.lastStatus?.$2, AccountStatus.active);
    expect(find.text('Pending (0)'), findsOneWidget);
    expect(find.text('No users here.'), findsOneWidget);

    await _tap(tester, find.text('Active (3)'));
    expect(find.text('admin@sys.my (you)'), findsOneWidget);
    // Siti and Ali have menus; the admin's own row has none.
    final menus = find.byWidgetPredicate((w) => w is AppMenu);
    expect(menus, findsNWidgets(2));
    await _tap(tester, menus.last);
    await _tap(tester, find.text('Disable'));
    expect(find.text('Disable ali@shop.my?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'Left the shop');
    await _tap(tester, find.text('Disable').last);
    expect(repo.lastStatus, ('u3', AccountStatus.disabled, 'Left the shop'));
    expect(find.text('Disabled (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
