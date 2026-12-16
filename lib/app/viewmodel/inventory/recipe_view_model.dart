import '../../model/inventory/inventory_models.dart';
import '../../model/network/my_response.dart';
import '../../model/sales/sales_models.dart';
import '../../repository/inventory_repository.dart';
import '../base_view_model.dart';

/// One product's recipe: which items, how much of each per product sold,
/// and what that costs at today's average prices. Owned by the page.
class RecipeViewModel extends BaseViewModel {
  RecipeViewModel({required this.companyId, required this.product, InventoryRepository? repository})
      : _inventory = repository ?? InventoryRepository();

  final String companyId;
  final ProductModel product;
  final InventoryRepository _inventory;

  List<InventoryItemModel> items = const [];
  List<RecipeLine> lines = const [];
  bool isLoading = false;
  bool isSaving = false;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    final (items, recipes) = await (
      _inventory.getItems(companyId: companyId),
      _inventory.getRecipes(companyId: companyId),
    ).wait;
    isLoading = false;
    if (items.isComplete && recipes.isComplete) {
      this.items = items.data ?? const [];
      lines = recipes.data?[product.id] ?? const [];
      notifyListeners();
    } else {
      notify(items.isComplete ? recipes : items);
    }
  }

  InventoryItemModel? itemOf(String id) => items.where((i) => i.id == id).firstOrNull;
  List<InventoryItemModel> get notAdded =>
      [for (final i in items) if (i.isActive && !lines.any((l) => l.itemId == i.id)) i];

  void add(InventoryItemModel item) {
    lines = [...lines, RecipeLine(itemId: item.id, qty: 1000)];
    notifyListeners();
  }

  void setQty(String itemId, int milli) {
    lines = [for (final l in lines) l.itemId == itemId ? RecipeLine(itemId: itemId, qty: milli) : l];
    notifyListeners();
  }

  void remove(String itemId) {
    lines = [for (final l in lines) if (l.itemId != itemId) l];
    notifyListeners();
  }

  /// Sen per product sold, at current average costs.
  int costOf(RecipeLine l) => ((itemOf(l.itemId)?.avgUnitCost ?? 0) * l.qty / 100000).round();
  int get cost => lines.fold(0, (s, l) => s + costOf(l));
  int get margin => product.price - cost;

  /// Margin as a share of the price, 0–100.
  int get marginPercent => product.price == 0 ? 0 : (margin * 100 / product.price).round();

  Future<MyResponse<void, dynamic>> save() async {
    isSaving = true;
    notifyListeners();
    final res = await _inventory.saveRecipe(productId: product.id, lines: lines);
    isSaving = false;
    notify(res);
    return res;
  }
}
