import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/account/account_model.dart';
import '../model/network/error_model.dart';
import '../model/network/my_response.dart';
import '../service/account_services.dart';

class AccountRepository {
  AccountRepository({AccountServices? services})
      : _services = services ?? AccountServices();

  final AccountServices _services;

  /// Sorted by code. Rows with an unknown type are skipped.
  Future<MyResponse<List<AccountModel>, dynamic>> getAccounts(
      {required String companyId}) async {
    final res = await _services.getAccounts(companyId: companyId);
    if (res.status != ResponseStatus.COMPLETE) {
      return MyResponse.error(res.error ?? S.current.errorGeneric);
    }
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data
          .whereType<Map<String, dynamic>>()
          .map(AccountModel.fromJson)
          .whereType<AccountModel>()
          .toList(),
    );
  }

  Future<MyResponse<List<AccountTemplateModel>, dynamic>> getTemplates() async {
    final res = await _services.getTemplates();
    if (res.status != ResponseStatus.COMPLETE) {
      return MyResponse.error(res.error ?? S.current.errorGeneric);
    }
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data
          .whereType<Map<String, dynamic>>()
          .map(AccountTemplateModel.fromJson)
          .whereType<AccountTemplateModel>()
          .toList(),
    );
  }

  Future<MyResponse<AccountModel, dynamic>> createAccount({
    required String companyId,
    required AccountDraft draft,
  }) async =>
      _single(await _services.createAccount(
          companyId: companyId, values: draft.toJson()));

  Future<MyResponse<AccountModel, dynamic>> updateAccount({
    required String id,
    required AccountDraft draft,
  }) async =>
      _single(await _services.updateAccount(id: id, values: draft.toJson()));

  Future<MyResponse<AccountModel, dynamic>> setActive({
    required AccountModel account,
    required bool isActive,
  }) async =>
      _single(await _services
          .updateAccount(id: account.id, values: {'is_active': isActive}));

  Future<MyResponse<void, dynamic>> deleteAccount({required String id}) async {
    final res = await _services.deleteAccount(id: id);
    if (res.status != ResponseStatus.COMPLETE) {
      return MyResponse.error(_mapError(res.error));
    }
    final data = res.data;
    if (data is List && data.isEmpty) {
      return MyResponse.error(S.current.errorNoPermission);
    }
    return MyResponse.complete(null);
  }

  MyResponse<AccountModel, dynamic> _single(MyResponse<dynamic, dynamic> res) {
    if (res.status != ResponseStatus.COMPLETE) {
      return MyResponse.error(_mapError(res.error));
    }
    final data = res.data;
    final account =
        data is Map<String, dynamic> ? AccountModel.fromJson(data) : null;
    if (account == null) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(account);
  }

  /// Known constraint violations become localized strings; anything else
  /// keeps the original exception (so 401/403 still reach BaseViewModel).
  Object _mapError(Object? error) {
    if (error is PostgrestException && error.message == 'system_account') {
      return S.current.errorSystemAccount;
    }
    return switch (postgresCodeOf(error)) {
      pgUniqueViolation => S.current.errorAccountCodeTaken,
      pgForeignKeyViolation => S.current.errorAccountInUse,
      _ => error ?? S.current.errorGeneric,
    };
  }
}
