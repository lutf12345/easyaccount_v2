import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/expense/expense_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/expense_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';
import '../shop/owner_money_view_model.dart' show EntryPreviewLine;

part 'expense_form_state.dart';

/// Record one expense: amount, what for, paid from (or not paid yet), date,
/// who was paid, note and receipt photo. Owned by the page.
class ExpenseFormViewModel extends BaseViewModel {
  ExpenseFormViewModel({
    required this.companyId,
    DateTime? today,
    ExpenseRepository? expenseRepository,
    AccountRepository? accountRepository,
  })  : _expenses = expenseRepository ?? ExpenseRepository(),
        _accounts = accountRepository ?? AccountRepository(),
        _state = ExpenseFormState(date: Dates.dateOnly(today ?? DateTime.now()));

  final String companyId;
  final ExpenseRepository _expenses;
  final AccountRepository _accounts;

  ExpenseFormState _state;
  ExpenseFormState get state => _state;

  void _updateState(ExpenseFormState newState) {
    _state = newState;
    notifyListeners();
  }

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
    final all = accounts.data ?? const <AccountModel>[];
    final cash = [for (final a in all) if (a.isCash && a.isActive) a];
    _updateState(_state.copyWith(
      isLoading: false,
      categories: [for (final c in categories.data ?? const <ExpenseCategoryModel>[]) if (c.isActive) c],
      accounts: all,
      paidFromId: cash.where((a) => a.systemKey == 'cash_drawer').firstOrNull?.id ?? cash.firstOrNull?.id,
    ));
  }

  void setAmount(int cents) => _updateState(_state.copyWith(amount: cents));
  void setCategory(String id) => _updateState(_state.copyWith(categoryId: id));
  void setDate(DateTime d) => _updateState(_state.copyWith(date: Dates.dateOnly(d)));

  /// Paid from a cash or bank account.
  void setPaidFrom(String accountId) => _updateState(_state.copyWith(paidFromId: accountId, notPaidYet: false));
  void setNotPaidYet() => _updateState(_state.copyWith(notPaidYet: true));

  void setReceipt(ReceiptFile? receipt) => _updateState(_state.copyWith(receipt: receipt, clearReceipt: receipt == null));

  Future<MyResponse<String, dynamic>> save({String? payee, String? note}) async {
    final categoryId = _state.categoryId;
    if (!_state.canSave || categoryId == null) return MyResponse.error(S.current.validationAmount);
    _updateState(_state.copyWith(isSaving: true));
    final res = await _expenses.recordExpense(
      companyId: companyId,
      date: _state.date,
      categoryId: categoryId,
      amount: _state.amount,
      paidFromAccountId: _state.notPaidYet ? null : _state.paidFromId,
      payee: payee,
      note: note,
      receipt: _state.receipt,
    );
    _state = _state.copyWith(isSaving: false);
    notify(res);
    return res;
  }
}
