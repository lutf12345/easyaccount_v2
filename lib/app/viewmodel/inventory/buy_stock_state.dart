part of 'buy_stock_view_model.dart';

class BuyStockState {
  const BuyStockState({
    required this.date,
    this.items = const [],
    this.accounts = const [],
    this.lines = const [],
    this.paidFromId,
    this.onCredit = false,
    this.isLoading = false,
    this.isSaving = false,
  });

  final DateTime date;

  /// Active items to choose from.
  final List<InventoryItemModel> items;
  final List<AccountModel> accounts;
  final List<PurchaseLine> lines;
  final String? paidFromId;

  /// Owed to the supplier: credited to Trade Payables.
  final bool onCredit;
  final bool isLoading;
  final bool isSaving;

  List<AccountModel> get cashAccounts => [for (final a in accounts) if (a.isCash && a.isActive) a];
  AccountModel? _account(String? id) => accounts.where((a) => a.id == id).firstOrNull;
  List<InventoryItemModel> get notAdded => [for (final i in items) if (!lines.any((l) => l.item.id == i.id)) i];

  int get total => lines.fold(0, (s, l) => s + l.totalCost);

  bool get canSave =>
      lines.isNotEmpty &&
      lines.every((l) => l.qty > 0) &&
      total > 0 &&
      (onCredit || _account(paidFromId) != null) &&
      !isSaving;

  /// Dr each inventory account / Cr cash, bank or Trade Payables.
  List<EntryPreviewLine> get preview {
    final byAccount = <String, int>{};
    for (final l in lines) {
      byAccount[l.item.accountId] = (byAccount[l.item.accountId] ?? 0) + l.totalCost;
    }
    final credit = onCredit
        ? accounts.where((a) => a.systemKey == 'payables').firstOrNull?.name ?? ''
        : _account(paidFromId)?.name ?? '';
    return [
      for (final MapEntry(key: id, value: v) in byAccount.entries) EntryPreviewLine(accountName: _account(id)?.name ?? '', debit: v),
      EntryPreviewLine(accountName: credit, credit: total),
    ];
  }

  BuyStockState copyWith({
    DateTime? date,
    List<InventoryItemModel>? items,
    List<AccountModel>? accounts,
    List<PurchaseLine>? lines,
    String? paidFromId,
    bool? onCredit,
    bool? isLoading,
    bool? isSaving,
  }) =>
      BuyStockState(
        date: date ?? this.date,
        items: items ?? this.items,
        accounts: accounts ?? this.accounts,
        lines: lines ?? this.lines,
        paidFromId: paidFromId ?? this.paidFromId,
        onCredit: onCredit ?? this.onCredit,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
