import '../model/network/my_response.dart';
import 'base_services.dart';

/// Shop setup and owner money: payment methods, onboarding, capital in and
/// drawings out.
class ShopServices extends BaseServices {
  ShopServices({super.client});

  static const String _methods = 'payment_methods';

  /// In display order.
  Future<MyResponse<dynamic, dynamic>> getPaymentMethods({required String companyId}) => callAPI((client) => client
      .from(_methods)
      .select('id, name, kind, account_id, is_active, sort')
      .eq('company_id', companyId)
      .order('sort'));

  Future<MyResponse<dynamic, dynamic>> updatePaymentMethod({
    required String id,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) => client
          .from(_methods)
          .update(values)
          .eq('id', id)
          .select('id, name, kind, account_id, is_active, sort')
          .single());

  /// Turns on the chosen payment methods, posts the opening balances against
  /// Capital and marks the company set up. Returns the entry id or null.
  Future<MyResponse<dynamic, dynamic>> completeOnboarding({
    required String companyId,
    required String openingDate,
    required List<String> paymentKinds,
    required List<Map<String, dynamic>> balances,
  }) =>
      callAPI((client) => client.rpc('complete_onboarding', params: {
            'p_company_id': companyId,
            'p_opening_date': openingDate,
            'p_payment_kinds': paymentKinds,
            'p_balances': balances,
          }));

  /// `kind` is `capital_in` or `drawing`. Returns the entry id.
  Future<MyResponse<dynamic, dynamic>> recordOwnerTransaction({
    required String companyId,
    required String kind,
    required String amount,
    required String cashAccountId,
    required String date,
    required String description,
  }) =>
      callAPI((client) => client.rpc('record_owner_transaction', params: {
            'p_company_id': companyId,
            'p_kind': kind,
            'p_amount': amount,
            'p_cash_account_id': cashAccountId,
            'p_date': date,
            'p_description': description,
          }));
}
