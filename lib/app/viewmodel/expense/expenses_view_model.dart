import '../../model/account/account_model.dart';
import '../../model/expense/expense_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/expense_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'expenses_state.dart';

/// The Spend tab and the spending report: one month's expenses by category,
/// and bills not paid yet. Owned by the page.
class ExpensesViewModel extends BaseViewModel {
  ExpensesViewModel({
    required this.companyId,
    DateTime? today,
    ExpenseRepository? expenseRepository,
    AccountRepository? accountRepository,
  })  : _today = Dates.dateOnly(today ?? DateTime.now()),
        _expenses = expenseRepository ?? ExpenseRepository(),
        _accounts = accountRepository ?? AccountRepository() {
    _state = ExpensesState(month: DateTime(_today.year, _today.month));
  }

  final String companyId;
  final DateTime _today;
  final ExpenseRepository _expenses;
  final AccountRepository _accounts;

  late ExpensesState _state;
  ExpensesState get state => _state;
  DateTime get today => _today;

  void _updateState(ExpensesState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Categories and accounts once, then the month.
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final (categories, accounts) = await (
      _expenses.getCategories(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
    ).wait;
    if (!categories.isComplete || !accounts.isComplete) {
      _state = _state.copyWith(isLoading: false);
      notify(categories.isComplete ? accounts : categories);
      return;
    }
    _state = _state.copyWith(categories: categories.data, accounts: accounts.data);
    await load();
  }

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final month = _state.month;
    final (list, unpaid) = await (
      _expenses.getExpenses(
        companyId: companyId,
        from: month,
        to: DateTime(month.year, month.month + 1, 0),
      ),
      _expenses.getExpenses(companyId: companyId, unpaidOnly: true),
    ).wait;
    if (month != _state.month) return; // superseded
    if (list.isComplete && unpaid.isComplete) {
      _updateState(_state.copyWith(isLoading: false, expenses: list.data, unpaid: unpaid.data));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(list.isComplete ? unpaid : list);
    }
  }

  /// [delta] months from the one shown; never past this month.
  Future<void> moveMonth(int delta) async {
    final m = DateTime(_state.month.year, _state.month.month + delta);
    if (m.isAfter(DateTime(_today.year, _today.month))) return;
    _updateState(_state.copyWith(month: m));
    await load();
  }

  Future<MyResponse<void, dynamic>> pay(ExpenseModel expense, String accountId, DateTime date) =>
      _act(() => _expenses.payExpense(expenseId: expense.id, paidFromAccountId: accountId, date: date));

  Future<MyResponse<void, dynamic>> voidExpense(ExpenseModel expense, String reason, DateTime date) =>
      _act(() => _expenses.voidExpense(expenseId: expense.id, date: date, reason: reason));

  Future<MyResponse<String, dynamic>> receiptUrl(ExpenseModel expense) async {
    final path = expense.receiptPath;
    if (path == null) return MyResponse.error(null);
    return _expenses.receiptUrl(path);
  }

  Future<MyResponse<void, dynamic>> _act(Future<MyResponse<void, dynamic>> Function() action) async {
    _updateState(_state.copyWith(isSaving: true));
    final res = await action();
    _state = _state.copyWith(isSaving: false);
    if (res.isComplete) {
      await load();
    } else {
      notify(res);
    }
    return res;
  }
}
