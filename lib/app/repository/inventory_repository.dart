import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/inventory/inventory_models.dart';
import '../model/network/my_response.dart';
import '../service/inventory_services.dart';
import '../utils/dates.dart';
import '../utils/money.dart';

/// Product id → its recipe lines.
typedef Recipes = Map<String, List<RecipeLine>>;

class InventoryRepository {
  InventoryRepository({InventoryServices? services}) : _services = services ?? InventoryServices();

  final InventoryServices _services;

  Future<MyResponse<List<InventoryItemModel>, dynamic>> getItems({required String companyId}) async {
    final res = await _services.getItems(companyId: companyId);
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(InventoryItemModel.fromJson).whereType<InventoryItemModel>().toList(),
    );
  }

  Future<MyResponse<InventoryItemModel, dynamic>> saveItem({
    required String companyId,
    String? id,
    required String name,
    required StockUnit unit,
    required String accountId,
    required int minLevel,
    bool isActive = true,
  }) async {
    final res = await _services.saveItem(companyId: companyId, id: id, values: {
      'name': name.trim(),
      'unit': unit.name,
      'inventory_account_id': accountId,
      'min_level': Qty.toJson(minLevel),
      'is_active': isActive,
    });
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final saved = res.data is Map<String, dynamic> ? InventoryItemModel.fromJson(res.data as Map<String, dynamic>) : null;
    return saved == null ? MyResponse.error(S.current.errorGeneric) : MyResponse.complete(saved);
  }

  Future<MyResponse<Recipes, dynamic>> getRecipes({required String companyId}) async {
    final res = await _services.getRecipes(companyId: companyId);
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    final recipes = <String, List<RecipeLine>>{};
    for (final row in data.whereType<Map<String, dynamic>>()) {
      final product = row['product_id'], item = row['item_id'];
      if (product is! String || item is! String) continue;
      (recipes[product] ??= []).add(RecipeLine(itemId: item, qty: Qty.fromJson(row['qty'])));
    }
    return MyResponse.complete(recipes);
  }

  Future<MyResponse<void, dynamic>> saveRecipe({required String productId, required List<RecipeLine> lines}) async {
    final res = await _services.saveRecipe(
      productId: productId,
      lines: [for (final l in lines) if (l.qty > 0) {'item_id': l.itemId, 'qty': Qty.toJson(l.qty)}],
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<List<StockMovementModel>, dynamic>> getMovements({required String itemId}) async {
    final res = await _services.getMovements(itemId: itemId);
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(StockMovementModel.fromJson).whereType<StockMovementModel>().toList(),
    );
  }

  Future<MyResponse<void, dynamic>> recordPurchase({
    required String companyId,
    required DateTime date,
    required List<PurchaseLine> lines,
    String? paidFromAccountId,
    String? supplier,
    String? note,
  }) async {
    String? clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
    final res = await _services.recordPurchase(
      companyId: companyId,
      date: Dates.toJson(date),
      items: [
        for (final l in lines)
          if (l.qty > 0) {'item_id': l.item.id, 'qty': Qty.toJson(l.qty), 'total_cost': Money.toJson(l.totalCost)},
      ],
      paidFromAccountId: paidFromAccountId,
      supplier: clean(supplier),
      note: clean(note),
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> paySupplier({
    required String companyId,
    required DateTime date,
    required int amount,
    required String cashAccountId,
    String? supplier,
  }) async {
    final res = await _services.paySupplier(
      companyId: companyId,
      date: Dates.toJson(date),
      amount: Money.toJson(amount),
      cashAccountId: cashAccountId,
      supplier: supplier == null || supplier.trim().isEmpty ? null : supplier.trim(),
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  /// [unitCost] in sen per unit.
  Future<MyResponse<void, dynamic>> setOpeningStock({
    required String itemId,
    required DateTime date,
    required int qty,
    required int unitCost,
  }) async {
    final res = await _services.setOpeningStock(
      itemId: itemId,
      date: Dates.toJson(date),
      qty: Qty.toJson(qty),
      unitCost: Money.toJson(unitCost),
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> recordWaste({
    required String itemId,
    required DateTime date,
    required int qty,
    required String reason,
  }) async {
    final res = await _services.recordWaste(itemId: itemId, date: Dates.toJson(date), qty: Qty.toJson(qty), reason: reason.trim());
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  /// [counts]: item id → counted quantity (thousandths).
  Future<MyResponse<void, dynamic>> recordCount({
    required String companyId,
    required DateTime date,
    required Map<String, int> counts,
  }) async {
    final res = await _services.recordCount(
      companyId: companyId,
      date: Dates.toJson(date),
      counts: [for (final MapEntry(key: id, value: q) in counts.entries) {'item_id': id, 'counted': Qty.toJson(q)}],
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'empty_purchase' => S.current.errorEmptyPurchase,
        'invalid_items' || 'invalid_amount' => S.current.validationAmount,
        'invalid_recipe' => S.current.errorRecipe,
        'item_has_movements' => S.current.errorItemHasMovements,
        'reason_required' => S.current.validationRequired,
        'invalid_cash_account' => S.current.errorPaymentAccount,
        'inventory_account_invalid' => S.current.errorInventoryAccount,
        'fiscal_year_closed' => S.current.errorFiscalYearClosed,
        'account_inactive' => S.current.errorEntryInactiveAccount,
        'not_allowed' => S.current.errorNoPermission,
        _ => null,
      };
      if (message != null) return message;
      if (error.code == '23505') return S.current.errorNameTaken;
    }
    return error ?? S.current.errorGeneric;
  }
}
