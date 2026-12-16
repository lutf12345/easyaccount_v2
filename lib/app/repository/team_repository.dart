import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/company/company_model.dart';
import '../model/network/my_response.dart';
import '../model/team/team_models.dart';
import '../service/team_services.dart';

class TeamRepository {
  TeamRepository({TeamServices? services}) : _services = services ?? TeamServices();

  final TeamServices _services;

  MyResponse<List<T>, dynamic> _list<T>(MyResponse<dynamic, dynamic> res, T? Function(Map<String, dynamic>) parse) {
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(data.whereType<Map<String, dynamic>>().map(parse).whereType<T>().toList());
  }

  Future<MyResponse<List<MemberModel>, dynamic>> getMembers({required String companyId}) async =>
      _list(await _services.getMembers(companyId: companyId), MemberModel.fromJson);

  Future<MyResponse<List<InviteModel>, dynamic>> getInvites({required String companyId}) async =>
      _list(await _services.getInvites(companyId: companyId), InviteModel.fromJson);

  Future<MyResponse<List<AuditLogModel>, dynamic>> getAuditLogs({required String companyId}) async =>
      _list(await _services.getAuditLogs(companyId: companyId), AuditLogModel.fromJson);

  /// Completes with the code.
  Future<MyResponse<String, dynamic>> createInvite({required String companyId, required MemberRole role}) async {
    final res = await _services.createInvite(companyId: companyId, role: role.json);
    final code = res.data;
    return res.isComplete && code is String ? MyResponse.complete(code) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> setRole({required String companyId, required String userId, required MemberRole role}) async {
    final res = await _services.setRole(companyId: companyId, userId: userId, role: role.json);
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> removeMember({required String companyId, required String userId}) async {
    final res = await _services.removeMember(companyId: companyId, userId: userId);
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'invalid_role' || 'member_not_found' => S.current.errorGeneric,
        'not_allowed' => S.current.errorNoPermission,
        _ => null,
      };
      if (message != null) return message;
    }
    return error ?? S.current.errorGeneric;
  }
}
