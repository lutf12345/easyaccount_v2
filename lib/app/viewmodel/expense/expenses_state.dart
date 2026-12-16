part of 'expenses_view_model.dart';

/// One category's spending in the month.
typedef CategoryTotal = ({ExpenseCategoryModel category, int amount, int count});

class ExpensesState {
  const ExpensesState({
    required this.month,
    this.expenses = const [],
    this.unpaid = const [],
    this.categories = const [],
    this.accounts = const [],
    this.isLoading = false,
    this.isSaving = false,
  });

  /// First day of the month shown.
  final DateTime month;

  /// The month's expenses, voided ones included (shown struck out).
  final List<ExpenseModel> expenses;

  /// Every bill not paid yet, any month.
  final List<ExpenseModel> unpaid;
  final List<ExpenseCategoryModel> categories;
  final List<AccountModel> accounts;
  final bool isLoading;
  final bool isSaving;

  ExpenseCategoryModel? categoryOf(ExpenseModel e) => categories.where((c) => c.id == e.categoryId).firstOrNull;
  AccountModel? accountOf(String? id) => accounts.where((a) => a.id == id).firstOrNull;

  List<AccountModel> get cashAccounts => [for (final a in accounts) if (a.isCash && a.isActive) a];

  List<ExpenseModel> get _counted => [for (final e in expenses) if (!e.isVoided) e];

  /// The month's spending, paid or not, voided left out.
  int get monthTotal => _counted.fold(0, (s, e) => s + e.amount);
  int get unpaidTotal => unpaid.fold(0, (s, e) => s + e.amount);

  /// Biggest first.
  List<CategoryTotal> get byCategory {
    final totals = <String, (int, int)>{};
    for (final e in _counted) {
      final (amount, count) = totals[e.categoryId] ?? (0, 0);
      totals[e.categoryId] = (amount + e.amount, count + 1);
    }
    return [
      for (final MapEntry(key: id, value: (amount, count)) in totals.entries)
        if (categories.where((c) => c.id == id).firstOrNull case final category?)
          (category: category, amount: amount, count: count),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
  }

  ExpensesState copyWith({
    DateTime? month,
    List<ExpenseModel>? expenses,
    List<ExpenseModel>? unpaid,
    List<ExpenseCategoryModel>? categories,
    List<AccountModel>? accounts,
    bool? isLoading,
    bool? isSaving,
  }) =>
      ExpensesState(
        month: month ?? this.month,
        expenses: expenses ?? this.expenses,
        unpaid: unpaid ?? this.unpaid,
        categories: categories ?? this.categories,
        accounts: accounts ?? this.accounts,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
