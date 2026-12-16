import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/sales/sales_models.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/sales/sales_report_page.dart';
import 'package:upsi_accounting/app/view/sales/sell_page.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/sales/pos_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/sales/sales_report_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/sales_view_models_test.dart' show FakeSalesRepository, posVm, sale;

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
  testWidgets('ring up a sale: menu, cart bar, checkout, receipt', (tester) async {
    final repo = FakeSalesRepository()..saleResult = MyResponse.complete((id: 'n', saleNo: 12, total: 1600));
    late PosViewModel vm;
    await _pump(
      tester,
      ChangeNotifierProvider(create: (_) => vm = posVm(repo), child: const SellView()),
    );

    expect(find.text('Beef Burger'), findsOneWidget);
    expect(find.text('Old'), findsNothing);
    await _tap(tester, find.text('Beef Burger'));
    await _tap(tester, find.text('Beef Burger'));
    await _tap(tester, find.text('Fries'));
    expect(find.text('3 items'), findsOneWidget);
    expect(find.text('Charge RM 16.00'), findsOneWidget);

    await _tap(tester, find.text('Charge RM 16.00'));
    expect(find.text('Payment'), findsOneWidget);
    expect(vm.state.payments.single.amount, 1600);
    await _tap(tester, find.text('Accounting entry'));
    expect(find.text('Cash on Hand'), findsWidgets);
    expect(find.text('Sales'), findsOneWidget);

    await _tap(tester, find.text('Complete sale'));
    expect(find.text('Sale #12 done'), findsOneWidget);
    expect(repo.lastSale?.$1.map((l) => (l.product.id, l.qty)), [('beef', 2), ('fries', 1)]);
    await _tap(tester, find.text('New sale').last);
    expect(find.text('Charge RM 16.00'), findsNothing); // cart emptied
    expect(tester.takeException(), isNull);
  });

  testWidgets("today's sales: list, details, cancel with a reason", (tester) async {
    final repo = FakeSalesRepository()..today = [sale(2, 1200), sale(1, 600, status: SaleStatus.voided)];
    await _pump(tester, ChangeNotifierProvider(create: (_) => posVm(repo), child: const SellView()));

    await _tap(tester, find.text("Today's sales"));
    expect(find.text('Today so far: RM 12.00'), findsOneWidget);
    expect(find.text('Sale #2'), findsOneWidget);
    expect(find.text('Sale #1'), findsOneWidget);

    await _tap(tester, find.text('Sale #2'));
    expect(find.text('Refund'), findsOneWidget);
    await _tap(tester, find.text('Cancel sale'));
    await tester.enterText(find.byType(TextFormField).last, 'Rang up twice');
    await _tap(tester, find.text('Confirm'));
    expect(repo.lastVoid, ('s2', 'Rang up twice'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sales report shows totals and best sellers', (tester) async {
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => SalesReportViewModel(companyId: 'c1', today: DateTime(2026, 12, 15), repository: FakeSalesRepository()),
        child: const SalesReportPage(),
      ),
    );
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('RM 23.00'), findsOneWidget); // kept after refunds
    expect(find.text('Best sellers'), findsOneWidget);
    expect(find.text('Beef Burger'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
