import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/sales/sales_models.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/inventory/buy_stock_page.dart';
import 'package:upsi_accounting/app/view/inventory/recipe_page.dart';
import 'package:upsi_accounting/app/view/inventory/stock_count_page.dart';
import 'package:upsi_accounting/app/view/inventory/stock_page.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/buy_stock_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/recipe_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/stock_count_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/stock_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/inventory_view_models_test.dart' show FakeInventoryRepository, stockAccounts;
import '../viewmodel/report_view_models_test.dart' show FakeReportRepository;

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view
    ..physicalSize = const Size(390, 844)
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
  testWidgets('stock view: value, low items, history, waste', (tester) async {
    final repo = FakeInventoryRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => StockViewModel(
          companyId: 'c1',
          inventoryRepository: repo,
          accountRepository: stockAccounts(),
          reportRepository: FakeReportRepository()..rowsFor = (_, __, ___) => const [],
        ),
        child: const StockView(),
      ),
    );
    expect(find.text('Stock worth RM 84.66'), findsOneWidget);
    expect(find.text('2 items running low'), findsOneWidget);
    expect(find.text('Low'), findsNWidgets(2));
    expect(find.text('Buy stock'), findsOneWidget);

    await _tap(tester, find.text('Burger bun'));
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Bought'), findsOneWidget);
    await _tap(tester, find.text('Record waste'));
    await tester.enterText(find.byType(TextFormField).last, '2');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Dropped'));
    await _tap(tester, find.text('Save'));
    expect(repo.lastWaste, ('bun', 2000, 'Dropped'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('buy stock: add items, amounts, owe supplier', (tester) async {
    final repo = FakeInventoryRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => BuyStockViewModel(companyId: 'c1', inventoryRepository: repo, accountRepository: stockAccounts()),
        child: const BuyStockPage(),
      ),
    );
    await _tap(tester, find.text('Add item'));
    await _tap(tester, find.text('Burger bun').last);
    await tester.enterText(find.byType(TextFormField).at(0), '100');
    await tester.enterText(find.byType(TextFormField).at(1), '50');
    await tester.pumpAndSettle();
    expect(find.text('RM 0.50 each'), findsOneWidget);
    await _tap(tester, find.text('Owe supplier'));
    await _tap(tester, find.text('Save'));
    expect(repo.lastPurchase?.single.qty, 100000);
    expect(repo.lastPurchase?.single.totalCost, 5000);
    expect(repo.lastPaidFrom, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('count stock shows the difference before saving', (tester) async {
    final repo = FakeInventoryRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(create: (_) => StockCountViewModel(companyId: 'c1', repository: repo), child: const StockCountPage()),
    );
    await tester.enterText(find.byType(TextFormField).first, '90');
    await tester.pumpAndSettle();
    expect(find.textContaining('-6 pcs'), findsOneWidget);
    await _tap(tester, find.text('Save'));
    expect(repo.lastCount, {'bun': 90000});
    expect(tester.takeException(), isNull);
  });

  testWidgets('recipe page shows cost and profit', (tester) async {
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => RecipeViewModel(
          companyId: 'c1',
          product: const ProductModel(id: 'beef', categoryId: 'b', name: 'Beef Burger', price: 600),
          repository: FakeInventoryRepository(),
        ),
        child: const RecipePage(),
      ),
    );
    expect(find.text('Beef Burger: ingredients'), findsOneWidget);
    expect(find.text('Cost to make one: RM 2.76'), findsOneWidget);
    expect(find.text('Profit per sale: RM 3.24 (54%)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
