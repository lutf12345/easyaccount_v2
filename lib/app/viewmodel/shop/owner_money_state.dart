part of 'owner_money_view_model.dart';

class OwnerMoneyState {
  const OwnerMoneyState({
    required this.kind,
    required this.date,
    this.amount = 0,
    this.cashAccounts = const [],
    this.cashAccountId,
    this.capitalName,
    this.drawingsName,
    this.isLoading = false,
    this.isSaving = false,
  });

  final OwnerMoneyKind kind;
  final DateTime date;

  /// Sen.
  final int amount;

  /// Where the money goes into or comes out of.
  final List<AccountModel> cashAccounts;
  final String? cashAccountId;
  final String? capitalName;
  final String? drawingsName;
  final bool isLoading;
  final bool isSaving;

  AccountModel? get cashAccount => cashAccounts.where((a) => a.id == cashAccountId).firstOrNull;

  bool get canSave => amount > 0 && cashAccount != null && !isSaving;

  /// The journal entry this will post: owner puts in → Dr cash, Cr Capital;
  /// takes out → Dr Drawings, Cr cash.
  List<EntryPreviewLine> get preview {
    final cash = cashAccount?.name ?? '';
    return switch (kind) {
      OwnerMoneyKind.capitalIn => [
          EntryPreviewLine(accountName: cash, debit: amount),
          EntryPreviewLine(accountName: capitalName ?? '', credit: amount),
        ],
      OwnerMoneyKind.drawing => [
          EntryPreviewLine(accountName: drawingsName ?? '', debit: amount),
          EntryPreviewLine(accountName: cash, credit: amount),
        ],
    };
  }

  OwnerMoneyState copyWith({
    OwnerMoneyKind? kind,
    DateTime? date,
    int? amount,
    List<AccountModel>? cashAccounts,
    String? cashAccountId,
    String? capitalName,
    String? drawingsName,
    bool? isLoading,
    bool? isSaving,
  }) =>
      OwnerMoneyState(
        kind: kind ?? this.kind,
        date: date ?? this.date,
        amount: amount ?? this.amount,
        cashAccounts: cashAccounts ?? this.cashAccounts,
        cashAccountId: cashAccountId ?? this.cashAccountId,
        capitalName: capitalName ?? this.capitalName,
        drawingsName: drawingsName ?? this.drawingsName,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
