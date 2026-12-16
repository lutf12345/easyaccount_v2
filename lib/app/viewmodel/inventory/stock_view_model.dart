import '../../model/account/account_model.dart';
import '../../model/inventory/inventory_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/inventory_repository.dart';
import '../../repository/report_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'stock_state.dart';

/// The Stock tab: every item with its level and value, what is running low,
/// and what the shop owes suppliers. Owned by the page.
class StockViewModel extends BaseViewModel {
  StockViewModel({
    required this.companyId,
    DateTime? today,
    InventoryRepository? inventoryRepository,
    AccountRepository? accountRepository,
    ReportRepository? reportRepository,
  })  : today = Dates.dateOnly(today ?? DateTime.now()),
        _inventory = inventoryRepository ?? InventoryRepository(),
        _accounts = accountRepository ?? AccountRepository(),
        _reports = reportRepository ?? ReportRepository();

  final String companyId;
  final DateTime today;
  final InventoryRepository _inventory;
  final AccountRepository _accounts;
  final ReportRepository _reports;

  StockState _state = const StockState();
  StockState get state => _state;

  void _updateState(StockState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final (items, accounts, tb) = await (
      _inventory.getItems(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
      _reports.getTrialBalance(companyId: companyId, asOf: today, includeClosing: false),
    ).wait;
    final failed = <MyResponse<dynamic, dynamic>>[items, accounts, tb].where((r) => !r.isComplete).firstOrNull;
    if (failed != null) {
      _state = _state.copyWith(isLoading: false);
      notify(failed);
      return;
    }
    final all = accounts.data ?? const <AccountModel>[];
    final payablesId = all.where((a) => a.systemKey == 'payables').firstOrNull?.id;
    final payables = tb.data?.rows.where((r) => r.accountId == payablesId).firstOrNull?.balance ?? 0;
    _updateState(_state.copyWith(
      isLoading: false,
      items: items.data,
      accounts: all,
      owedToSuppliers: -payables,
    ));
  }

  void setLowOnly(bool value) => _updateState(_state.copyWith(lowOnly: value));

  Future<MyResponse<InventoryItemModel, dynamic>> saveItem({
    InventoryItemModel? existing,
    required String name,
    required StockUnit unit,
    required String accountId,
    required int minLevel,
    bool isActive = true,
  }) async {
    final res = await _inventory.saveItem(
      companyId: companyId,
      id: existing?.id,
      name: name,
      unit: unit,
      accountId: accountId,
      minLevel: minLevel,
      isActive: isActive,
    );
    final saved = res.data;
    if (res.isComplete && saved != null) {
      _updateState(_state.copyWith(
        items: [for (final i in _state.items) if (i.id != saved.id) i, saved]..sort((a, b) => a.name.compareTo(b.name)),
      ));
    } else if (isUrgent(res)) {
      notify(res);
    }
    return res;
  }

  Future<MyResponse<List<StockMovementModel>, dynamic>> movements(InventoryItemModel item) =>
      _inventory.getMovements(itemId: item.id);

  Future<MyResponse<void, dynamic>> setOpeningStock(InventoryItemModel item, int qty, int unitCost) =>
      _act(() => _inventory.setOpeningStock(itemId: item.id, date: today, qty: qty, unitCost: unitCost));

  Future<MyResponse<void, dynamic>> recordWaste(InventoryItemModel item, int qty, String reason) =>
      _act(() => _inventory.recordWaste(itemId: item.id, date: today, qty: qty, reason: reason));

  Future<MyResponse<void, dynamic>> paySupplier(int amount, String cashAccountId, String? supplier) => _act(() =>
      _inventory.paySupplier(companyId: companyId, date: today, amount: amount, cashAccountId: cashAccountId, supplier: supplier));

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
