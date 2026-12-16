import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../domain/inventory.dart';

/// Every ingredient, by name. Reloads when stock changes.
final ingredientsProvider = FutureProvider.autoDispose<List<Ingredient>>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(inventoryServiceProvider).ingredients();
});

final stockAlertsProvider = FutureProvider.autoDispose<List<StockAlert>>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(inventoryServiceProvider).alerts(today: ref.watch(clockProvider)());
});

final stockValuationProvider = FutureProvider.autoDispose<Map<InventoryAccount, Money>>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(inventoryServiceProvider).valuation();
});

/// Movements for one ingredient (or all when null), newest first.
final stockMovementsProvider =
    FutureProvider.autoDispose.family<List<StockMovement>, String?>((ref, ingredientId) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(inventoryServiceProvider).movements(ingredientId: ingredientId);
});

final stockBatchesProvider =
    FutureProvider.autoDispose.family<List<StockBatch>, String>((ref, ingredientId) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(inventoryServiceProvider).batches(ingredientId);
});

/// Theoretical cost of a product from its active recipe (null: no recipe).
final recipeCostProvider = FutureProvider.autoDispose.family<RecipeCost?, String>((ref, productId) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(inventoryServiceProvider).recipeCost(productId);
});

final activeRecipeProvider = FutureProvider.autoDispose.family<Recipe?, String>((ref, productId) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(inventoryServiceProvider).activeRecipe(productId);
});
