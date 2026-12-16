import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/expense/expense_models.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/expense/expense_form_page.dart';
import 'package:upsi_accounting/app/view/expense/spend_page.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/expense/expense_form_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/expense/expenses_view_model.dart';

import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/expense_view_models_test.dart' show FakeExpenseRepository, chartRepo, expense;

Future<void> _pump(WidgetTester tester, Widget home, {MemberRole role = MemberRole.owner}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final company = CompanyViewModel(
    repository: FakeCompanyRepository()
      ..membership = MyResponse.complete(MembershipModel(company: const CompanyModel(id: 'c1', name: 'Kedai Ali'), role: role)),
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
  testWidgets('record an unpaid bill with category chips and the entry preview', (tester) async {
    final repo = FakeExpenseRepository();
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => ExpenseFormViewModel(companyId: 'c1', expenseRepository: repo, accountRepository: chartRepo()),
        child: const ExpenseFormPage(),
      ),
    );

    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Old'), findsNothing); // inactive category
    await tester.enterText(find.byType(TextFormField).first, '180.40');
    await _tap(tester, find.text('Electricity'));
    await _tap(tester, find.text('Not paid yet'));
    expect(find.textContaining('bill to pay later'), findsOneWidget);
    await _tap(tester, find.text('Accounting entry'));
    expect(find.text('Accrued Expenses'), findsOneWidget);
    expect(find.text('Electricity Expense'), findsOneWidget);

    await _tap(tester, find.text('Save'));
    expect(repo.lastRecord?.$1, 'elec');
    expect(repo.lastRecord?.$2, 18040);
    expect(repo.lastRecord?.$3, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('spend view: breakdown, unpaid bills, pay one', (tester) async {
    final repo = FakeExpenseRepository()
      ..monthList = [
        expense('a', 'rent', 120000, DateTime(2026, 12, 2), payee: 'Landlord'),
        expense('b', 'elec', 18040, DateTime(2026, 12, 3), status: ExpenseStatus.unpaid),
      ]
      ..unpaidList = [expense('b', 'elec', 18040, DateTime(2026, 12, 3), status: ExpenseStatus.unpaid)];
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => ExpensesViewModel(
          companyId: 'c1',
          today: DateTime(2026, 12, 15),
          expenseRepository: repo,
          accountRepository: chartRepo(),
        ),
        child: const SpendView(),
      ),
    );

    expect(find.text('Spent in December 2026'), findsOneWidget);
    expect(find.text('RM 1,380.40'), findsOneWidget);
    expect(find.text('Bills not paid yet'), findsOneWidget);
    expect(find.text('RM 180.40 to pay'), findsOneWidget);
    expect(find.text('Record expense'), findsOneWidget);

    await _tap(tester, find.text('Pay now'));
    expect(find.text('Pay this bill'), findsOneWidget);
    await _tap(tester, find.text('Bank Account'));
    await _tap(tester, find.text('Pay now').last);
    expect(repo.lastPay?.$1, 'b');
    expect(repo.lastPay?.$2, 'bank');
    expect(tester.takeException(), isNull);
  });

  testWidgets('viewers see spending without the record button', (tester) async {
    await _pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => ExpensesViewModel(
          companyId: 'c1',
          today: DateTime(2026, 12, 15),
          expenseRepository: FakeExpenseRepository(),
          accountRepository: chartRepo(),
        ),
        child: const SpendView(),
      ),
      role: MemberRole.viewer,
    );
    expect(find.text('No spending recorded this month.'), findsOneWidget);
    expect(find.text('Record expense'), findsNothing);
  });
}
