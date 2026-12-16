import '../model/network/my_response.dart';
import 'base_services.dart';

/// The signed-in user's account status, and the admin's user management.
class AdminServices extends BaseServices {
  AdminServices({super.client});

  /// `{status, is_admin, reason}` for the signed-in user.
  Future<MyResponse<dynamic, dynamic>> myAccount() => callAPI((client) => client.rpc('my_account'));

  /// Every account, newest first. Admins only.
  Future<MyResponse<dynamic, dynamic>> listUsers() => callAPI((client) => client.rpc('admin_list_users'));

  /// [status] is `active` or `disabled`.
  Future<MyResponse<dynamic, dynamic>> setStatus({required String userId, required String status, String? reason}) =>
      callAPI((client) => client.rpc('admin_set_status', params: {
            'p_user_id': userId,
            'p_status': status,
            'p_reason': reason,
          }));

  Future<MyResponse<dynamic, dynamic>> setAdmin({required String userId, required bool value}) =>
      callAPI((client) => client.rpc('admin_set_admin', params: {'p_user_id': userId, 'p_value': value}));
}
