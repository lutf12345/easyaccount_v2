part of 'expense_categories_view_model.dart';

class ExpenseCategoriesState {
  const ExpenseCategoriesState({
    this.categories = const [],
    this.accounts = const [],
    this.isLoading = false,
    this.isSaving = false,
  });

  final List<ExpenseCategoryModel> categories;

  /// Expense accounts a category can post to.
  final List<AccountModel> accounts;
  final bool isLoading;
  final bool isSaving;

  AccountModel? accountOf(String id) => accounts.where((a) => a.id == id).firstOrNull;

  ExpenseCategoriesState copyWith({
    List<ExpenseCategoryModel>? categories,
    List<AccountModel>? accounts,
    bool? isLoading,
    bool? isSaving,
  }) =>
      ExpenseCategoriesState(
        categories: categories ?? this.categories,
        accounts: accounts ?? this.accounts,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
