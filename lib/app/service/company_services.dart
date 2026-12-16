import '../model/network/my_response.dart';
import 'base_services.dart';

class CompanyServices extends BaseServices {
  CompanyServices({super.client});

  static const String _membersTable = 'company_members';

  /// The signed-in user's membership row with its company embedded, or null.
  Future<MyResponse<dynamic, dynamic>> getMyMembership() => callAPI((client) {
        final userId = client.auth.currentUser?.id;
        if (userId == null) return Future.value(null);
        return client
            .from(_membersTable)
            .select('role, companies(*)')
            .eq('user_id', userId)
            .limit(1)
            .maybeSingle();
      });

  /// Joins a shop with an invite code. Returns the company id.
  Future<MyResponse<dynamic, dynamic>> acceptInvite({required String code}) =>
      callAPI((client) => client.rpc('accept_invite', params: {'p_code': code}));

  /// Creates the company, makes the caller its owner and seeds the default
  /// chart of accounts. Returns the new company id.
  Future<MyResponse<dynamic, dynamic>> createCompany({
    required String name,
    String? registrationNo,
    required int fiscalYearStartMonth,
  }) =>
      callAPI((client) => client.rpc('create_company', params: {
            'p_name': name,
            'p_registration_no': registrationNo,
            'p_fiscal_year_start_month': fiscalYearStartMonth,
          }));
}
