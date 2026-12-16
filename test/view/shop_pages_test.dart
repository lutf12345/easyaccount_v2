import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/repository/shop_repository.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/shop/owner_money_page.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/shop/onboarding_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/shop/owner_money_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import '../viewmodel/shop_view_models_test.dart' show FakeShopRepository, shopChart;

// OnboardingPage builds its own VM; the view is tested through the same
// widget tree with an injected VM.
import 'package:upsi_accounting/app/view/shop/onboarding_page.dart' as onboarding;

Future<CompanyViewModel> _company() async {
  final c = CompanyViewModel(
    repository: FakeCompanyRepository()
      ..membership = MyResponse.complete(const MembershipModel(
        company: CompanyModel(id: 'c1', name: 'Kedai Ali'),
        role: MemberRole.owner,
      )),
  );
  await c.load();
  return c;
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final company = await _company();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: company),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: App(home: home),
  ));
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view, then taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('owner money: amount, account chips, entry preview, save', (tester) async {
    final shop = FakeShopRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => OwnerMoneyViewModel(
          companyId: 'c1',
          kind: OwnerMoneyKind.capitalIn,
          accountRepository: FakeAccountRepository()..list = MyResponse.complete(shopChart),
          shopRepository: shop,
        ),
        child: const OwnerMoneyPage(),
      ),
    );

    expect(find.text('Cash on Hand'), findsOneWidget);
    expect(find.text('Bank Account'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '250');
    await _tap(tester, find.text('Bank Account'));
    await _tap(tester, find.text('Accounting entry'));
    expect(find.text('Capital'), findsOneWidget);
    expect(find.text('250.00'), findsNWidgets(2));

    await _tap(tester, find.text('Save'));
    expect(shop.lastOwner, (OwnerMoneyKind.capitalIn, 25000, 'bank', 'Owner put money in'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding walks four steps and shows the starting capital', (tester) async {
    final shop = FakeShopRepository();
    final vm = OnboardingViewModel(
      companyId: 'c1',
      onFinished: () async {},
      accountRepository: FakeAccountRepository()..list = MyResponse.complete(shopChart),
      shopRepository: shop,
    );
    await _pump(tester, ChangeNotifierProvider.value(value: vm, child: const onboarding.OnboardingView()));

    expect(find.text('How do customers pay?'), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await _tap(tester, find.text('Card'));
    await _tap(tester, find.text('Next'));

    expect(find.text('Cash in the drawer', findRichText: true), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '8000');
    await _tap(tester, find.text('Next'));

    expect(find.text('What does the shop already own?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '6000'); // kitchen equipment (stock is set per item)
    await _tap(tester, find.text('Next'));

    expect(find.text('Does the shop owe anyone money?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '5000'); // bank loan
    await tester.pumpAndSettle();
    expect(find.text('RM 14,000.00'), findsOneWidget); // has
    expect(find.text('RM 9,000.00'), findsOneWidget); // capital

    await _tap(tester, find.text('Start using BurgerBoss'));
    expect(shop.lastOnboarding?.$2, {'bank': 800000, 'kit': 600000, 'loan': 500000});
    expect(tester.takeException(), isNull);
  });
}
