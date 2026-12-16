import '../model/network/my_response.dart';
import 'base_services.dart';

/// Stock: items, recipes, movements, purchases, supplier payments, waste,
/// counts and starting stock.
class InventoryServices extends BaseServices {
  InventoryServices({super.client});

  static const String _items = 'inventory_items';
  static const String _itemColumns =
      'id, name, unit, inventory_account_id, min_level, qty_on_hand, avg_unit_cost, is_active';

  Future<MyResponse<dynamic, dynamic>> getItems({required String companyId}) =>
      callAPI((client) => client.from(_items).select(_itemColumns).eq('company_id', companyId).order('name'));

  Future<MyResponse<dynamic, dynamic>> saveItem({
    required String companyId,
    String? id,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) => id == null
          ? client.from(_items).insert({...values, 'company_id': companyId}).select(_itemColumns).single()
          : client.from(_items).update(values).eq('id', id).select(_itemColumns).single());

  /// Every recipe line of the company: product_id, item_id, qty.
  Future<MyResponse<dynamic, dynamic>> getRecipes({required String companyId}) =>
      callAPI((client) => client.from('recipes').select('product_id, item_id, qty').eq('company_id', companyId));

  Future<MyResponse<dynamic, dynamic>> saveRecipe({required String productId, required List<Map<String, dynamic>> lines}) =>
      callAPI((client) => client.rpc('save_recipe', params: {'p_product_id': productId, 'p_lines': lines}));

  /// Newest first.
  Future<MyResponse<dynamic, dynamic>> getMovements({required String itemId, int limit = 100}) => callAPI((client) => client
      .from('stock_movements')
      .select('kind, movement_date, qty, value, qty_after, reason')
      .eq('item_id', itemId)
      .order('created_at', ascending: false)
      .limit(limit));

  Future<MyResponse<dynamic, dynamic>> recordPurchase({
    required String companyId,
    required String date,
    required List<Map<String, dynamic>> items,
    String? paidFromAccountId,
    String? supplier,
    String? note,
  }) =>
      callAPI((client) => client.rpc('record_stock_purchase', params: {
            'p_company_id': companyId,
            'p_date': date,
            'p_items': items,
            'p_paid_from_account_id': paidFromAccountId,
            'p_supplier': supplier,
            'p_note': note,
          }));

  Future<MyResponse<dynamic, dynamic>> paySupplier({
    required String companyId,
    required String date,
    required String amount,
    required String cashAccountId,
    String? supplier,
  }) =>
      callAPI((client) => client.rpc('pay_supplier', params: {
            'p_company_id': companyId,
            'p_date': date,
            'p_amount': amount,
            'p_cash_account_id': cashAccountId,
            'p_supplier': supplier,
          }));

  Future<MyResponse<dynamic, dynamic>> setOpeningStock({
    required String itemId,
    required String date,
    required String qty,
    required String unitCost,
  }) =>
      callAPI((client) => client.rpc('set_opening_stock',
          params: {'p_item_id': itemId, 'p_date': date, 'p_qty': qty, 'p_unit_cost': unitCost}));

  Future<MyResponse<dynamic, dynamic>> recordWaste({
    required String itemId,
    required String date,
    required String qty,
    required String reason,
  }) =>
      callAPI((client) =>
          client.rpc('record_waste', params: {'p_item_id': itemId, 'p_date': date, 'p_qty': qty, 'p_reason': reason}));

  Future<MyResponse<dynamic, dynamic>> recordCount({
    required String companyId,
    required String date,
    required List<Map<String, dynamic>> counts,
  }) =>
      callAPI((client) =>
          client.rpc('record_stock_count', params: {'p_company_id': companyId, 'p_date': date, 'p_counts': counts}));
}
