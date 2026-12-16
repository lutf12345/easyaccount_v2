import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/admin/admin_models.dart';
import '../model/network/my_response.dart';
import '../service/admin_services.dart';

class AdminRepository {
  AdminRepository({AdminServices? services}) : _services = services ?? AdminServices();

  final AdminServices _services;

  Future<MyResponse<AccountModel, dynamic>> getMyAccount() async {
    final res = await _services.myAccount();
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final account = AccountModel.fromJson(res.data);
    return account == null ? MyResponse.error(S.current.errorGeneric) : MyResponse.complete(account);
  }

  Future<MyResponse<List<AppUserModel>, dynamic>> getUsers() async {
    final res = await _services.listUsers();
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(AppUserModel.fromJson).whereType<AppUserModel>().toList(),
    );
  }

  /// [status] is [AccountStatus.active] or [AccountStatus.disabled].
  Future<MyResponse<void, dynamic>> setStatus({
    required String userId,
    required AccountStatus status,
    String? reason,
  }) async {
    final trimmed = reason?.trim();
    final res = await _services.setStatus(
      userId: userId,
      status: status.json,
      reason: trimmed == null || trimmed.isEmpty ? null : trimmed,
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> setAdmin({required String userId, required bool value}) async {
    final res = await _services.setAdmin(userId: userId, value: value);
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'not_allowed' => S.current.errorNoPermission,
        'cannot_change_self' => S.current.errorCannotChangeSelf,
        'account_not_active' => S.current.errorAccountNotActive,
        'user_not_found' || 'invalid_status' => S.current.errorGeneric,
        _ => null,
      };
      if (message != null) return message;
    }
    return error ?? S.current.errorGeneric;
  }
}
