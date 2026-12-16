import '../../model/inventory/inventory_models.dart';
import '../../model/network/my_response.dart';
import '../../repository/inventory_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

/// Stock count: enter what is really on the shelf; differences are shown
/// in units and RM before saving. Owned by the page.
class StockCountViewModel extends BaseViewModel {
  StockCountViewModel({required this.companyId, DateTime? today, InventoryRepository? repository})
      : today = Dates.dateOnly(today ?? DateTime.now()),
        _inventory = repository ?? InventoryRepository();

  final String companyId;
  final DateTime today;
  final InventoryRepository _inventory;

  List<InventoryItemModel> items = const [];

  /// Item id → counted thousandths. Items not entered aren't changed.
  final Map<String, int> counted = {};
  bool isLoading = false;
  bool isSaving = false;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    final res = await _inventory.getItems(companyId: companyId);
    isLoading = false;
    if (res.isComplete) {
      items = [for (final i in res.data ?? const <InventoryItemModel>[]) if (i.isActive) i];
      notifyListeners();
    } else {
      notify(res);
    }
  }

  void setCounted(InventoryItemModel item, int? milli) {
    milli == null ? counted.remove(item.id) : counted[item.id] = milli;
    notifyListeners();
  }

  /// Counted − on record, thousandths (null when not counted).
  int? difference(InventoryItemModel item) => counted[item.id] == null ? null : counted[item.id]! - item.qtyOnHand;

  /// Sen at average cost; negative = shortfall (shrinkage).
  int differenceValue(InventoryItemModel item) =>
      ((difference(item) ?? 0) * item.avgUnitCost / 100000).round();

  int get totalDifferenceValue => items.fold(0, (s, i) => s + differenceValue(i));

  Future<MyResponse<void, dynamic>> save() async {
    isSaving = true;
    notifyListeners();
    final res = await _inventory.recordCount(companyId: companyId, date: today, counts: Map.of(counted));
    isSaving = false;
    notify(res);
    return res;
  }
}
