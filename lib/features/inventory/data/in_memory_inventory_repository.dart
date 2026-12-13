import '../domain/inventory.dart';

/// Demo-mode store for ingredients, movements, batches and recipes.
/// Only [InventoryService] writes to it.
class InMemoryInventoryRepository {
  final _ingredients = <String, Ingredient>{};
  final _movements = <StockMovement>[];
  final _batches = <StockBatch>[];
  final _recipes = <Recipe>[];

  /// Idempotency key → ids of the movements it created (empty when the
  /// operation changed nothing, e.g. a count that matched the books).
  final _keys = <String, List<String>>{};

  List<Ingredient> get ingredients => List.unmodifiable(_ingredients.values);

  Ingredient? ingredient(String id) => _ingredients[id];

  void putIngredient(Ingredient i) => _ingredients[i.id] = i;

  List<StockMovement> get movements => List.unmodifiable(_movements);

  List<StockMovement>? movementsForKey(String key) {
    final ids = _keys[key];
    if (ids == null) return null;
    return [for (final id in ids) _movements.firstWhere((m) => m.id == id)];
  }

  void addMovements(List<StockMovement> movements, String key) {
    _movements.addAll(movements);
    _keys[key] = [for (final m in movements) m.id];
  }

  List<StockBatch> batchesFor(String ingredientId) =>
      _batches.where((b) => b.ingredientId == ingredientId).toList();

  List<StockBatch> get batches => List.unmodifiable(_batches);

  void putBatch(StockBatch b) {
    final i = _batches.indexWhere((x) => x.id == b.id);
    if (i < 0) {
      _batches.add(b);
    } else {
      _batches[i] = b;
    }
  }

  List<Recipe> recipesFor(String productId) =>
      _recipes.where((r) => r.productId == productId).toList()
        ..sort((a, b) => a.version.compareTo(b.version));

  void addRecipe(Recipe r) => _recipes.add(r);
}
