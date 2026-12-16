part of 'expense_form_view_model.dart';

class ExpenseFormState {
  const ExpenseFormState({
    required this.date,
    this.amount = 0,
    this.categoryId,
    this.paidFromId,
    this.notPaidYet = false,
    this.receipt,
    this.categories = const [],
    this.accounts = const [],
    this.isLoading = false,
    this.isSaving = false,
  });

  final DateTime date;

  /// Sen.
  final int amount;
  final String? categoryId;

  /// The cash or bank account it's paid from, unless [notPaidYet].
  final String? paidFromId;

  /// A bill to pay later: credited to Accrued Expenses.
  final bool notPaidYet;
  final ReceiptFile? receipt;
  final List<ExpenseCategoryModel> categories;
  final List<AccountModel> accounts;
  final bool isLoading;
  final bool isSaving;

  List<AccountModel> get cashAccounts => [for (final a in accounts) if (a.isCash && a.isActive) a];
  ExpenseCategoryModel? get category => categories.where((c) => c.id == categoryId).firstOrNull;
  AccountModel? _account(String? id) => accounts.where((a) => a.id == id).firstOrNull;

  bool get canSave =>
      amount > 0 && category != null && (notPaidYet || _account(paidFromId) != null) && !isSaving;

  /// Dr the category's expense account; Cr cash/bank, or Accrued Expenses
  /// when not paid yet.
  List<EntryPreviewLine> get preview {
    final expense = _account(category?.accountId)?.name ?? '';
    final credit = notPaidYet
        ? accounts.where((a) => a.systemKey == 'accrued').firstOrNull?.name ?? ''
        : _account(paidFromId)?.name ?? '';
    return [
      EntryPreviewLine(accountName: expense, debit: amount),
      EntryPreviewLine(accountName: credit, credit: amount),
    ];
  }

  ExpenseFormState copyWith({
    DateTime? date,
    int? amount,
    String? categoryId,
    String? paidFromId,
    bool? notPaidYet,
    ReceiptFile? receipt,
    bool clearReceipt = false,
    List<ExpenseCategoryModel>? categories,
    List<AccountModel>? accounts,
    bool? isLoading,
    bool? isSaving,
  }) =>
      ExpenseFormState(
        date: date ?? this.date,
        amount: amount ?? this.amount,
        categoryId: categoryId ?? this.categoryId,
        paidFromId: paidFromId ?? this.paidFromId,
        notPaidYet: notPaidYet ?? this.notPaidYet,
        receipt: clearReceipt ? null : (receipt ?? this.receipt),
        categories: categories ?? this.categories,
        accounts: accounts ?? this.accounts,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
