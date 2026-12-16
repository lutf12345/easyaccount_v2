import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/network/my_response.dart';
import '../model/report/report_models.dart';
import '../model/report/statement_models.dart';
import '../service/report_services.dart';
import '../utils/dates.dart';
import '../utils/money.dart';

class ReportRepository {
  ReportRepository({ReportServices? services}) : _services = services ?? ReportServices();

  final ReportServices _services;

  Future<MyResponse<LedgerModel, dynamic>> getLedger({
    required String accountId,
    required DateTime from,
    required DateTime to,
  }) async {
    final res = await _services.getLedger(accountId: accountId, from: Dates.toJson(from), to: Dates.toJson(to));
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! Map<String, dynamic>) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(LedgerModel.fromJson(data));
  }

  Future<MyResponse<TrialBalanceModel, dynamic>> getTrialBalance({
    required String companyId,
    required DateTime asOf,
    bool includeAdjusting = true,
    bool includeClosing = true,
  }) async {
    final res = await _services.getTrialBalance(
      companyId: companyId,
      asOf: Dates.toJson(asOf),
      includeAdjusting: includeAdjusting,
      includeClosing: includeClosing,
    );
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(TrialBalanceModel(
      asOf: asOf,
      rows: data
          .whereType<Map<String, dynamic>>()
          .map(TrialBalanceRow.fromJson)
          .whereType<TrialBalanceRow>()
          .toList(),
    ));
  }

  Future<MyResponse<CashFlowStatement, dynamic>> getCashFlow({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async {
    final res = await _services.getCashFlow(companyId: companyId, from: Dates.toJson(from), to: Dates.toJson(to));
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! Map<String, dynamic>) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(CashFlowStatement.fromJson(data, from: from, to: to));
  }

  Future<MyResponse<PeriodActivityModel, dynamic>> getPeriodActivity({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async {
    final res = await _services.getPeriodActivity(companyId: companyId, from: Dates.toJson(from), to: Dates.toJson(to));
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(PeriodActivityModel.fromRows(data, from: from, to: to));
  }

  /// Oldest first.
  Future<MyResponse<List<FiscalYearModel>, dynamic>> getFiscalYears({required String companyId}) async {
    final res = await _services.getFiscalYears(companyId: companyId);
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(FiscalYearModel.fromJson).whereType<FiscalYearModel>().toList(),
    );
  }

  /// Completes with the year's net income (sen).
  Future<MyResponse<int, dynamic>> closeFiscalYear({
    required String companyId,
    required String fiscalYearId,
    required String capitalAccountId,
    required String incomeSummaryAccountId,
  }) async {
    final res = await _services.closeFiscalYear(
      companyId: companyId,
      fiscalYearId: fiscalYearId,
      capitalAccountId: capitalAccountId,
      incomeSummaryAccountId: incomeSummaryAccountId,
    );
    if (!res.isComplete) return MyResponse.error(_mapCloseError(res.error));
    final data = res.data;
    if (data is! Map) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(Money.fromJson(data['net_income']));
  }

  Object _mapCloseError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'earlier_year_open' => S.current.errorEarlierYearOpen,
        'drafts_in_year' => S.current.errorDraftsInYear,
        'invalid_closing_accounts' => S.current.errorInvalidClosingAccounts,
        'fiscal_year_closed' => S.current.errorFiscalYearClosed,
        'fiscal_year_not_found' => S.current.errorGeneric,
        'not_allowed' => S.current.errorNoPermission,
        _ => null,
      };
      if (message != null) return message;
    }
    return error ?? S.current.errorGeneric;
  }
}
