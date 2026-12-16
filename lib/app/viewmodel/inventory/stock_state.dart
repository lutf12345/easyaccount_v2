part of 'stock_view_model.dart';

class StockState {
  const StockState({
    this.items = const [],
    this.accounts = const [],
    this.owedToSuppliers = 0,
    this.lowOnly = false,
    this.isLoading = false,
    this.isSaving = false,
  });

  /// By name, inactive ones included.
  final List<InventoryItemModel> items;
  final List<AccountModel> accounts;

  /// Trade Payables balance, sen.
  final int owedToSuppliers;
  final bool lowOnly;
  final bool isLoading;
  final bool isSaving;

  List<InventoryItemModel> get active => [for (final i in items) if (i.isActive) i];
  List<InventoryItemModel> get low => [for (final i in active) if (i.isLow) i];
  List<InventoryItemModel> get shown => lowOnly ? low : items;

  /// All stock at average cost, sen.
  int get totalValue => active.fold(0, (s, i) => s + i.value);

  /// Where an item's value is kept: non-cash current assets.
  List<AccountModel> get inventoryAccounts => [
        for (final a in accounts)
          if (a.subtype == AccountSubtype.currentAsset && !a.isCash && !a.isContra && a.isActive) a,
      ];
  List<AccountModel> get cashAccounts => [for (final a in accounts) if (a.isCash && a.isActive) a];
  AccountModel? accountByKey(String key) => accounts.where((a) => a.systemKey == key).firstOrNull;

  StockState copyWith({
    List<InventoryItemModel>? items,
    List<AccountModel>? accounts,
    int? owedToSuppliers,
    bool? lowOnly,
    bool? isLoading,
    bool? isSaving,
  }) =>
      StockState(
        items: items ?? this.items,
        accounts: accounts ?? this.accounts,
        owedToSuppliers: owedToSuppliers ?? this.owedToSuppliers,
        lowOnly: lowOnly ?? this.lowOnly,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
