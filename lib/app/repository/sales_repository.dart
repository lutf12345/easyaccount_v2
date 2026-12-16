import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/network/my_response.dart';
import '../model/sales/sales_models.dart';
import '../service/sales_services.dart';
import '../utils/dates.dart';
import '../utils/money.dart';

class SalesRepository {
  SalesRepository({SalesServices? services}) : _services = services ?? SalesServices();

  final SalesServices _services;

  MyResponse<List<T>, dynamic> _list<T>(MyResponse<dynamic, dynamic> res, T? Function(Map<String, dynamic>) parse) {
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(data.whereType<Map<String, dynamic>>().map(parse).whereType<T>().toList());
  }

  Future<MyResponse<List<ProductCategoryModel>, dynamic>> getCategories({required String companyId}) async =>
      _list(await _services.getCategories(companyId: companyId), ProductCategoryModel.fromJson);

  Future<MyResponse<List<ProductModel>, dynamic>> getProducts({required String companyId}) async =>
      _list(await _services.getProducts(companyId: companyId), ProductModel.fromJson);

  Future<MyResponse<ProductCategoryModel, dynamic>> saveCategory({
    required String companyId,
    String? id,
    required String name,
    bool isActive = true,
  }) async {
    final res = await _services.saveCategory(
      companyId: companyId,
      id: id,
      values: {'name': name.trim(), 'is_active': isActive},
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final saved = res.data is Map<String, dynamic> ? ProductCategoryModel.fromJson(res.data as Map<String, dynamic>) : null;
    return saved == null ? MyResponse.error(S.current.errorGeneric) : MyResponse.complete(saved);
  }

  Future<MyResponse<ProductModel, dynamic>> saveProduct({
    required String companyId,
    String? id,
    required String categoryId,
    required String name,
    required int price,
    bool isActive = true,
  }) async {
    final res = await _services.saveProduct(
      companyId: companyId,
      id: id,
      values: {'category_id': categoryId, 'name': name.trim(), 'price': Money.toJson(price), 'is_active': isActive},
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final saved = res.data is Map<String, dynamic> ? ProductModel.fromJson(res.data as Map<String, dynamic>) : null;
    return saved == null ? MyResponse.error(S.current.errorGeneric) : MyResponse.complete(saved);
  }

  Future<MyResponse<List<SaleModel>, dynamic>> getSales({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async =>
      _list(await _services.getSales(companyId: companyId, from: Dates.toJson(from), to: Dates.toJson(to)),
          SaleModel.fromJson);

  Future<MyResponse<RecordedSale, dynamic>> recordSale({
    required String companyId,
    required DateTime date,
    required List<CartLine> cart,
    required int discount,
    required List<PaymentLine> payments,
    String? note,
  }) async {
    final res = await _services.recordSale(
      companyId: companyId,
      date: Dates.toJson(date),
      items: [for (final l in cart) {'product_id': l.product.id, 'qty': l.qty}],
      discount: Money.toJson(discount),
      payments: [
        for (final p in payments)
          if (p.amount > 0) {'payment_method_id': p.method.id, 'amount': Money.toJson(p.amount)},
      ],
      note: note == null || note.trim().isEmpty ? null : note.trim(),
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    if (data is! Map || data['id'] is! String || data['sale_no'] is! int) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete((id: data['id'] as String, saleNo: data['sale_no'] as int, total: Money.fromJson(data['total'])));
  }

  Future<MyResponse<void, dynamic>> voidSale({required String saleId, required DateTime date, required String reason}) async {
    final res = await _services.voidSale(saleId: saleId, date: Dates.toJson(date), reason: reason.trim());
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> refundSale({
    required String saleId,
    required DateTime date,
    required String reason,
    required String cashAccountId,
  }) async {
    final res = await _services.refundSale(
      saleId: saleId,
      date: Dates.toJson(date),
      reason: reason.trim(),
      cashAccountId: cashAccountId,
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> recordCardPayout({
    required String companyId,
    required DateTime date,
    required int received,
    required int fee,
    required String bankAccountId,
  }) async {
    final res = await _services.recordCardPayout(
      companyId: companyId,
      date: Dates.toJson(date),
      received: Money.toJson(received),
      fee: Money.toJson(fee),
      bankAccountId: bankAccountId,
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<SalesReportModel, dynamic>> salesReport({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async {
    final res = await _services.salesReport(companyId: companyId, from: Dates.toJson(from), to: Dates.toJson(to));
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! Map<String, dynamic>) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(SalesReportModel.fromJson(data, from: from, to: to));
  }

  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'empty_sale' => S.current.errorEmptySale,
        'invalid_items' => S.current.errorSaleItems,
        'invalid_discount' => S.current.errorSaleDiscount,
        'invalid_payments' || 'payments_not_total' => S.current.errorSalePayments,
        'sale_not_completed' => S.current.errorSaleChanged,
        'nothing_to_refund' => S.current.errorNothingToRefund,
        'reason_required' => S.current.validationRequired,
        'reversal_before_original' => S.current.errorDateBeforeSale,
        'invalid_amount' => S.current.validationAmount,
        'invalid_cash_account' => S.current.errorPaymentAccount,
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
