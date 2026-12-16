import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/network/my_response.dart';
import '../model/shop/payment_method_model.dart';
import '../service/shop_services.dart';
import '../utils/dates.dart';
import '../utils/money.dart';

/// Owner money: put into the shop (capital) or taken out (drawings).
enum OwnerMoneyKind {
  capitalIn('capital_in'),
  drawing('drawing');

  const OwnerMoneyKind(this.json);
  final String json;
}

class ShopRepository {
  ShopRepository({ShopServices? services}) : _services = services ?? ShopServices();

  final ShopServices _services;

  Future<MyResponse<List<PaymentMethodModel>, dynamic>> getPaymentMethods({required String companyId}) async {
    final res = await _services.getPaymentMethods(companyId: companyId);
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(PaymentMethodModel.fromJson).whereType<PaymentMethodModel>().toList(),
    );
  }

  Future<MyResponse<PaymentMethodModel, dynamic>> updatePaymentMethod(PaymentMethodModel method) async {
    final res = await _services.updatePaymentMethod(
      id: method.id,
      values: {'account_id': method.accountId, 'is_active': method.isActive},
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    final saved = data is Map<String, dynamic> ? PaymentMethodModel.fromJson(data) : null;
    return saved == null ? MyResponse.error(S.current.errorGeneric) : MyResponse.complete(saved);
  }

  /// [balances]: account id → amount in sen on the account's normal side.
  Future<MyResponse<void, dynamic>> completeOnboarding({
    required String companyId,
    required DateTime openingDate,
    required Set<PaymentKind> paymentKinds,
    required Map<String, int> balances,
  }) async {
    final res = await _services.completeOnboarding(
      companyId: companyId,
      openingDate: Dates.toJson(openingDate),
      paymentKinds: [for (final k in paymentKinds) k.toJson()],
      balances: [
        for (final MapEntry(key: id, value: cents) in balances.entries)
          if (cents > 0) {'account_id': id, 'amount': Money.toJson(cents)},
      ],
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  /// Completes with the posted entry id.
  Future<MyResponse<String, dynamic>> recordOwnerTransaction({
    required String companyId,
    required OwnerMoneyKind kind,
    required int amount,
    required String cashAccountId,
    required DateTime date,
    required String description,
  }) async {
    final res = await _services.recordOwnerTransaction(
      companyId: companyId,
      kind: kind.json,
      amount: Money.toJson(amount),
      cashAccountId: cashAccountId,
      date: Dates.toJson(date),
      description: description.trim(),
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final id = res.data;
    return id is String ? MyResponse.complete(id) : MyResponse.error(S.current.errorGeneric);
  }

  /// Known RPC errors become localized strings; anything else keeps the
  /// original exception (so 401/403 still reach BaseViewModel).
  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'already_onboarded' => S.current.errorAlreadyOnboarded,
        'invalid_balances' || 'invalid_amount' => S.current.validationAmount,
        'invalid_cash_account' || 'payment_account_invalid' => S.current.errorPaymentAccount,
        'fiscal_year_closed' => S.current.errorFiscalYearClosed,
        'account_inactive' => S.current.errorEntryInactiveAccount,
        'not_allowed' => S.current.errorNoPermission,
        _ => null,
      };
      if (message != null) return message;
    }
    return error ?? S.current.errorGeneric;
  }
}
