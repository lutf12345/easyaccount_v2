import '../../model/account/account_model.dart';
import '../../model/expense/expense_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/expense_repository.dart';
import '../base_view_model.dart';

part 'expense_categories_state.dart';

/// Expense categories: add your own, rename, change the account it posts to,
/// switch off. Owned by the page.
class ExpenseCategoriesViewModel extends BaseViewModel {
  ExpenseCategoriesViewModel({
    required this.companyId,
    ExpenseRepository? expenseRepository,
    AccountRepository? accountRepository,
  })  : _expenses = expenseRepository ?? ExpenseRepository(),
        _accounts = accountRepository ?? AccountRepository();

  final String companyId;
  final ExpenseRepository _expenses;
  final AccountRepository _accounts;

  ExpenseCategoriesState _state = const ExpenseCategoriesState();
  ExpenseCategoriesState get state => _state;

  void _updateState(ExpenseCategoriesState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final (categories, accounts) = await (
      _expenses.getCategories(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
    ).wait;
    if (categories.isComplete && accounts.isComplete) {
      _updateState(_state.copyWith(
        isLoading: false,
        categories: categories.data,
        accounts: [
          for (final a in accounts.data ?? const <AccountModel>[])
            if (a.type == AccountType.expense && a.isActive && !a.isContra) a,
        ],
      ));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(categories.isComplete ? accounts : categories);
    }
  }

  /// Creates, or updates [existing]. Returns the result for the dialog.
  Future<MyResponse<ExpenseCategoryModel, dynamic>> save({
    ExpenseCategoryModel? existing,
    required String name,
    required String icon,
    required String accountId,
    bool isActive = true,
  }) async {
    _updateState(_state.copyWith(isSaving: true));
    final res = await _expenses.saveCategory(
      companyId: companyId,
      id: existing?.id,
      name: name,
      icon: icon,
      accountId: accountId,
      isActive: isActive,
    );
    final saved = res.data;
    if (res.isComplete && saved != null) {
      _updateState(_state.copyWith(
        isSaving: false,
        categories: [
          for (final c in _state.categories)
            if (c.id != saved.id) c,
          saved,
        ]..sort((a, b) => a.sort != b.sort ? a.sort.compareTo(b.sort) : a.name.compareTo(b.name)),
      ));
    } else {
      _state = _state.copyWith(isSaving: false);
      if (isUrgent(res)) notify(res);
      notifyListeners();
    }
    return res;
  }
}
