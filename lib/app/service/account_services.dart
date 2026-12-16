import '../model/network/my_response.dart';
import 'base_services.dart';

class AccountServices extends BaseServices {
  AccountServices({super.client});

  static const String _table = 'accounts';

  /// RLS limits rows to the caller's company; the filter keeps it explicit.
  Future<MyResponse<dynamic, dynamic>> getAccounts({required String companyId}) =>
      callAPI((client) => client
          .from(_table)
          .select()
          .eq('company_id', companyId)
          .order('code', ascending: true));

  Future<MyResponse<dynamic, dynamic>> createAccount({
    required String companyId,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) => client
          .from(_table)
          .insert({...values, 'company_id': companyId})
          .select()
          .single());

  Future<MyResponse<dynamic, dynamic>> updateAccount({
    required String id,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) => client.from(_table).update(values).eq('id', id).select().single());

  /// The global account template library, in statement order.
  Future<MyResponse<dynamic, dynamic>> getTemplates() => callAPI((client) => client
      .from('account_templates')
      .select('name, type, subtype, normal_balance, is_cash, cash_flow_activity')
      .order('id', ascending: true));

  /// Returns the deleted rows: an empty list means RLS hid the row.
  Future<MyResponse<dynamic, dynamic>> deleteAccount({required String id}) =>
      callAPI((client) => client.from(_table).delete().eq('id', id).select('id'));
}
