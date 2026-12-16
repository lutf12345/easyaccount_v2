import '../model/network/my_response.dart';
import 'base_services.dart';

/// Members, invites and the audit log.
class TeamServices extends BaseServices {
  TeamServices({super.client});

  Future<MyResponse<dynamic, dynamic>> getMembers({required String companyId}) => callAPI((client) => client
      .from('company_members')
      .select('user_id, role, email, created_at')
      .eq('company_id', companyId)
      .order('created_at'));

  /// Unused, unexpired codes; newest first.
  Future<MyResponse<dynamic, dynamic>> getInvites({required String companyId}) => callAPI((client) => client
      .from('company_invites')
      .select('code, role, expires_at')
      .eq('company_id', companyId)
      .isFilter('used_by', null)
      .gt('expires_at', DateTime.now().toUtc().toIso8601String())
      .order('created_at', ascending: false));

  Future<MyResponse<dynamic, dynamic>> createInvite({required String companyId, required String role}) =>
      callAPI((client) => client.rpc('create_invite', params: {'p_company_id': companyId, 'p_role': role}));

  Future<MyResponse<dynamic, dynamic>> setRole({required String companyId, required String userId, required String role}) =>
      callAPI((client) =>
          client.rpc('set_member_role', params: {'p_company_id': companyId, 'p_user_id': userId, 'p_role': role}));

  Future<MyResponse<dynamic, dynamic>> removeMember({required String companyId, required String userId}) =>
      callAPI((client) => client.rpc('remove_member', params: {'p_company_id': companyId, 'p_user_id': userId}));

  /// Newest first.
  Future<MyResponse<dynamic, dynamic>> getAuditLogs({required String companyId, int limit = 200}) => callAPI((client) => client
      .from('audit_logs')
      .select('action, summary, details, actor_email, created_at')
      .eq('company_id', companyId)
      .order('created_at', ascending: false)
      .limit(limit));
}
