import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/inventory/inventory_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/inventory_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';
import '../shop/owner_money_view_model.dart' show EntryPreviewLine;

part 'buy_stock_state.dart';

/// Buy stock: items, quantities and what each line cost, paid now or owed
/// to the supplier. Owned by the page.
class BuyStockViewModel extends BaseViewModel {
  BuyStockViewModel({
    required this.companyId,
    DateTime? today,
    InventoryRepository? inventoryRepository,
    AccountRepository? accountRepository,
  })  : _inventory = inventoryRepository ?? InventoryRepository(),
        _accounts = accountRepository ?? AccountRepository(),
        _state = BuyStockState(date: Dates.dateOnly(today ?? DateTime.now()));

  final String companyId;
  final InventoryRepository _inventory;
  final AccountRepository _accounts;

  BuyStockState _state;
  BuyStockState get state => _state;

  void _updateState(BuyStockState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final (items, accounts) = await (
      _inventory.getItems(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
    ).wait;
    if (!items.isComplete || !accounts.isComplete) {
      _state = _state.copyWith(isLoading: false);
      notify(items.isComplete ? accounts : items);
      return;
    }
    final all = accounts.data ?? const <AccountModel>[];
    final cash = [for (final a in all) if (a.isCash && a.isActive) a];
    _updateState(_state.copyWith(
      isLoading: false,
      items: [for (final i in items.data ?? const <InventoryItemModel>[]) if (i.isActive) i],
      accounts: all,
      paidFromId: cash.where((a) => a.systemKey == 'cash_drawer').firstOrNull?.id ?? cash.firstOrNull?.id,
    ));
  }

  /// Adds [item] (once) to the purchase.
  void addItem(InventoryItemModel item) {
    if (_state.lines.any((l) => l.item.id == item.id)) return;
    _updateState(_state.copyWith(lines: [..._state.lines, PurchaseLine(item: item)]));
  }

  void removeLine(int i) => _updateState(_state.copyWith(lines: [..._state.lines]..removeAt(i)));

  void setQty(int i, int milli) => _setLine(i, _state.lines[i].copyWith(qty: milli));
  void setCost(int i, int cents) => _setLine(i, _state.lines[i].copyWith(totalCost: cents));

  void _setLine(int i, PurchaseLine line) => _updateState(_state.copyWith(lines: [..._state.lines]..[i] = line));

  void setPaidFrom(String id) => _updateState(_state.copyWith(paidFromId: id, onCredit: false));
  void setOnCredit() => _updateState(_state.copyWith(onCredit: true));
  void setDate(DateTime d) => _updateState(_state.copyWith(date: Dates.dateOnly(d)));

  Future<MyResponse<void, dynamic>> save({String? supplier, String? note}) async {
    if (!_state.canSave) return MyResponse.error(S.current.validationAmount);
    _updateState(_state.copyWith(isSaving: true));
    final res = await _inventory.recordPurchase(
      companyId: companyId,
      date: _state.date,
      lines: _state.lines,
      paidFromAccountId: _state.onCredit ? null : _state.paidFromId,
      supplier: supplier,
      note: note,
    );
    _state = _state.copyWith(isSaving: false);
    notify(res);
    return res;
  }
}
