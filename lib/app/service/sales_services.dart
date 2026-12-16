import '../model/network/my_response.dart';
import 'base_services.dart';

/// Menu (product categories, products), sales, card payouts, sales report.
class SalesServices extends BaseServices {
  SalesServices({super.client});

  static const String _categories = 'product_categories';
  static const String _products = 'products';
  static const String _categoryColumns = 'id, key, name, sort, is_active';
  static const String _productColumns = 'id, category_id, name, price, is_active, sort';
  static const String _saleColumns = '*, sale_items(*), sale_payments(*)';

  Future<MyResponse<dynamic, dynamic>> getCategories({required String companyId}) => callAPI((client) =>
      client.from(_categories).select(_categoryColumns).eq('company_id', companyId).order('sort').order('name'));

  Future<MyResponse<dynamic, dynamic>> getProducts({required String companyId}) => callAPI((client) =>
      client.from(_products).select(_productColumns).eq('company_id', companyId).order('sort').order('name'));

  Future<MyResponse<dynamic, dynamic>> saveCategory({
    required String companyId,
    String? id,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) => id == null
          ? client.from(_categories).insert({...values, 'company_id': companyId}).select(_categoryColumns).single()
          : client.from(_categories).update(values).eq('id', id).select(_categoryColumns).single());

  Future<MyResponse<dynamic, dynamic>> saveProduct({
    required String companyId,
    String? id,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) => id == null
          ? client.from(_products).insert({...values, 'company_id': companyId}).select(_productColumns).single()
          : client.from(_products).update(values).eq('id', id).select(_productColumns).single());

  /// Newest first. Dates are `yyyy-MM-dd`.
  Future<MyResponse<dynamic, dynamic>> getSales({required String companyId, required String from, required String to}) =>
      callAPI((client) => client
          .from('sales')
          .select(_saleColumns)
          .eq('company_id', companyId)
          .gte('sale_date', from)
          .lte('sale_date', to)
          .order('sale_no', ascending: false));

  /// Returns `{"id", "sale_no", "total"}`.
  Future<MyResponse<dynamic, dynamic>> recordSale({
    required String companyId,
    required String date,
    required List<Map<String, dynamic>> items,
    required String discount,
    required List<Map<String, dynamic>> payments,
    String? note,
  }) =>
      callAPI((client) => client.rpc('record_sale', params: {
            'p_company_id': companyId,
            'p_date': date,
            'p_items': items,
            'p_discount': discount,
            'p_payments': payments,
            'p_note': note,
          }));

  Future<MyResponse<dynamic, dynamic>> voidSale({required String saleId, required String date, required String reason}) =>
      callAPI((client) => client.rpc('void_sale', params: {'p_sale_id': saleId, 'p_date': date, 'p_reason': reason}));

  Future<MyResponse<dynamic, dynamic>> refundSale({
    required String saleId,
    required String date,
    required String reason,
    required String cashAccountId,
  }) =>
      callAPI((client) => client.rpc('refund_sale', params: {
            'p_sale_id': saleId,
            'p_date': date,
            'p_reason': reason,
            'p_cash_account_id': cashAccountId,
          }));

  Future<MyResponse<dynamic, dynamic>> recordCardPayout({
    required String companyId,
    required String date,
    required String received,
    required String fee,
    required String bankAccountId,
  }) =>
      callAPI((client) => client.rpc('record_card_payout', params: {
            'p_company_id': companyId,
            'p_date': date,
            'p_received': received,
            'p_fee': fee,
            'p_bank_account_id': bankAccountId,
          }));

  Future<MyResponse<dynamic, dynamic>> salesReport({required String companyId, required String from, required String to}) =>
      callAPI((client) =>
          client.rpc('sales_report', params: {'p_company_id': companyId, 'p_from': from, 'p_to': to}));
}
