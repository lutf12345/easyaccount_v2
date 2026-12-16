import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/expense/expense_models.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/repository/expense_repository.dart';
import 'package:upsi_accounting/app/viewmodel/expense/expense_categories_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/expense/expense_form_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/expense/expenses_view_model.dart';

import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import 'shop_view_models_test.dart' show acct, shopChart;

final expenseChart = [
  ...shopChart,
  acct('accr', '2100', 'Accrued Expenses', AccountSubtype.currentLiability, key: 'accrued'),
  acct('rentAcc', '6100', 'Rent Expense', AccountSubtype.operatingExpense),
  acct('elecAcc', '6200', 'Electricity Expense', AccountSubtype.operatingExpense),
];

const rentCat = ExpenseCategoryModel(id: 'rent', key: 'rent', name: 'Rent', icon: 'store', accountId: 'rentAcc', sort: 10);
const elecCat =
    ExpenseCategoryModel(id: 'elec', key: 'electricity', name: 'Electricity', icon: 'bolt', accountId: 'elecAcc', sort: 20);
const oldCat = ExpenseCategoryModel(id: 'old', name: 'Old', accountId: 'elecAcc', isActive: false);

ExpenseModel expense(String id, String cat, int amount, DateTime date,
        {ExpenseStatus status = ExpenseStatus.paid, String? payee, String? from = 'drawer'}) =>
    ExpenseModel(
      id: id,
      date: date,
      categoryId: cat,
      amount: amount,
      status: status,
      payee: payee,
      paidFromAccountId: status == ExpenseStatus.unpaid ? null : from,
    );

class FakeExpenseRepository extends ExpenseRepository {
  List<ExpenseCategoryModel> categories = const [rentCat, elecCat, oldCat];
  List<ExpenseModel> monthList = const [];
  List<ExpenseModel> unpaidList = const [];
  final List<(DateTime?, DateTime?, bool)> queries = [];
  (String, int, String?, ReceiptFile?, String?, String?)? lastRecord;
  (String, String, DateTime)? lastPay;
  (String, String, DateTime)? lastVoid;
  MyResponse<String, dynamic> recordResult = MyResponse.complete('x1');

  @override
  Future<MyResponse<List<ExpenseCategoryModel>, dynamic>> getCategories({required String companyId}) async =>
      MyResponse.complete(categories);

  @override
  Future<MyResponse<List<ExpenseModel>, dynamic>> getExpenses({
    required String companyId,
    DateTime? from,
    DateTime? to,
    bool unpaidOnly = false,
  }) async {
    queries.add((from, to, unpaidOnly));
    return MyResponse.complete(unpaidOnly ? unpaidList : monthList);
  }

  @override
  Future<MyResponse<String, dynamic>> recordExpense({
    required String companyId,
    required DateTime date,
    required String categoryId,
    required int amount,
    String? paidFromAccountId,
    String? payee,
    String? note,
    ReceiptFile? receipt,
  }) async {
    lastRecord = (categoryId, amount, paidFromAccountId, receipt, payee, note);
    return recordResult;
  }

  @override
  Future<MyResponse<void, dynamic>> payExpense({
    required String expenseId,
    required String paidFromAccountId,
    required DateTime date,
  }) async {
    lastPay = (expenseId, paidFromAccountId, date);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> voidExpense({
    required String expenseId,
    required DateTime date,
    required String reason,
  }) async {
    lastVoid = (expenseId, reason, date);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<ExpenseCategoryModel, dynamic>> saveCategory({
    required String companyId,
    String? id,
    required String name,
    required String icon,
    required String accountId,
    bool isActive = true,
  }) async =>
      MyResponse.complete(
          ExpenseCategoryModel(id: id ?? 'new', name: name, icon: icon, accountId: accountId, isActive: isActive));
}

FakeAccountRepository chartRepo() => FakeAccountRepository()..list = MyResponse.complete(expenseChart);

void main() {
  group('ExpensesViewModel', () {
    late FakeExpenseRepository repo;
    late ExpensesViewModel vm;
    setUp(() async {
      repo = FakeExpenseRepository()
        ..monthList = [
          expense('a', 'rent', 120000, DateTime(2026, 12, 2), payee: 'Landlord'),
          expense('b', 'elec', 18040, DateTime(2026, 12, 3), status: ExpenseStatus.unpaid),
          expense('c', 'elec', 5000, DateTime(2026, 12, 4)),
          expense('d', 'rent', 99900, DateTime(2026, 12, 5), status: ExpenseStatus.voided),
        ]
        ..unpaidList = [expense('b', 'elec', 18040, DateTime(2026, 12, 3), status: ExpenseStatus.unpaid)];
      vm = ExpensesViewModel(
        companyId: 'c1',
        today: DateTime(2026, 12, 15),
        expenseRepository: repo,
        accountRepository: chartRepo(),
      );
      await vm.start();
    });

    test('loads this month and every unpaid bill', () {
      expect(repo.queries, [(DateTime(2026, 12), DateTime(2026, 12, 31), false), (null, null, true)]);
      expect(vm.state.cashAccounts.map((a) => a.id), ['drawer', 'bank']);
    });

    test('totals leave voided out; categories biggest first', () {
      expect(vm.state.monthTotal, 143040);
      expect(vm.state.unpaidTotal, 18040);
      expect(vm.state.byCategory.map((r) => (r.category.id, r.amount, r.count)), [('rent', 120000, 1), ('elec', 23040, 2)]);
    });

    test('months move back but not past this month', () async {
      await vm.moveMonth(1);
      expect(vm.state.month, DateTime(2026, 12));
      await vm.moveMonth(-1);
      expect(vm.state.month, DateTime(2026, 11));
      expect(repo.queries[repo.queries.length - 2], (DateTime(2026, 11), DateTime(2026, 11, 30), false));
    });

    test('pay and void call the repository and reload', () async {
      final before = repo.queries.length;
      await vm.pay(vm.state.unpaid.single, 'bank', DateTime(2026, 12, 15));
      expect(repo.lastPay, ('b', 'bank', DateTime(2026, 12, 15)));
      await vm.voidExpense(vm.state.expenses.first, 'Wrong', DateTime(2026, 12, 15));
      expect(repo.lastVoid, ('a', 'Wrong', DateTime(2026, 12, 15)));
      expect(repo.queries.length, before + 4);
      expect(vm.state.isSaving, isFalse);
    });
  });

  group('ExpenseFormViewModel', () {
    late FakeExpenseRepository repo;
    late ExpenseFormViewModel vm;
    setUp(() async {
      repo = FakeExpenseRepository();
      vm = ExpenseFormViewModel(
        companyId: 'c1',
        today: DateTime(2026, 12, 15, 18),
        expenseRepository: repo,
        accountRepository: chartRepo(),
      );
      await vm.start();
    });

    test('active categories only; cash drawer preselected; nothing to save yet', () {
      expect(vm.state.categories.map((c) => c.id), ['rent', 'elec']);
      expect(vm.state.paidFromId, 'drawer');
      expect(vm.state.canSave, isFalse);
      vm.setAmount(5000);
      expect(vm.state.canSave, isFalse); // no category
      vm.setCategory('elec');
      expect(vm.state.canSave, isTrue);
    });

    test('preview: Dr expense / Cr cash, or Cr Accrued Expenses when not paid yet', () {
      vm
        ..setAmount(18040)
        ..setCategory('elec')
        ..setPaidFrom('bank');
      expect(vm.state.preview.map((l) => (l.accountName, l.debit, l.credit)),
          [('Electricity Expense', 18040, 0), ('Bank Account', 0, 18040)]);
      vm.setNotPaidYet();
      expect(vm.state.preview.last.accountName, 'Accrued Expenses');
    });

    test('save: not paid yet sends no account; receipt goes along', () async {
      const receipt = ReceiptFile(bytes: [1, 2, 3], extension: 'png');
      vm
        ..setAmount(18040)
        ..setCategory('elec')
        ..setNotPaidYet()
        ..setReceipt(receipt);
      expect(receipt.contentType, 'image/png');
      final res = await vm.save(payee: 'TNB', note: 'Nov bill');
      expect(res.isComplete, isTrue);
      expect(repo.lastRecord, ('elec', 18040, null, receipt, 'TNB', 'Nov bill'));
    });

    test('a failed save is published', () async {
      repo.recordResult = MyResponse.error('upload failed');
      vm
        ..setAmount(100)
        ..setCategory('rent');
      await vm.save();
      expect(vm.response.status, ResponseStatus.ERROR);
      expect(vm.state.isSaving, isFalse);
    });
  });

  group('ExpenseCategoriesViewModel', () {
    test('offers expense accounts; a new category is added in place', () async {
      final vm = ExpenseCategoriesViewModel(
        companyId: 'c1',
        expenseRepository: FakeExpenseRepository(),
        accountRepository: chartRepo(),
      );
      await vm.load();
      expect(vm.state.accounts.map((a) => a.id), ['rentAcc', 'elecAcc']);
      final res = await vm.save(name: 'Pest control', icon: 'cleaning', accountId: 'elecAcc');
      expect(res.isComplete, isTrue);
      expect(vm.state.categories.map((c) => c.name), contains('Pest control'));
    });
  });
}
