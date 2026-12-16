import '../model/network/my_response.dart';
import 'base_services.dart';

/// Read-only reports computed in Postgres from posted journal lines.
class ReportServices extends BaseServices {
  ReportServices({super.client});

  /// Dates are `yyyy-MM-dd`.
  Future<MyResponse<dynamic, dynamic>> getLedger({
    required String accountId,
    required String from,
    required String to,
  }) =>
      callAPI((client) => client.rpc('account_ledger', params: {
            'p_account_id': accountId,
            'p_from': from,
            'p_to': to,
          }));

  Future<MyResponse<dynamic, dynamic>> getTrialBalance({
    required String companyId,
    required String asOf,
    required bool includeAdjusting,
    required bool includeClosing,
  }) =>
      callAPI((client) => client.rpc('trial_balance', params: {
            'p_company_id': companyId,
            'p_as_of': asOf,
            'p_include_adjusting': includeAdjusting,
            'p_include_closing': includeClosing,
          }));

  /// Direct-method cash flows for the period. Dates are `yyyy-MM-dd`.
  Future<MyResponse<dynamic, dynamic>> getCashFlow({
    required String companyId,
    required String from,
    required String to,
  }) =>
      callAPI((client) => client.rpc('cash_flow_statement', params: {
            'p_company_id': companyId,
            'p_from': from,
            'p_to': to,
          }));

  /// Debits and credits per account between two dates, closing entries
  /// left out.
  Future<MyResponse<dynamic, dynamic>> getPeriodActivity({
    required String companyId,
    required String from,
    required String to,
  }) =>
      callAPI((client) => client.rpc('period_activity', params: {
            'p_company_id': companyId,
            'p_from': from,
            'p_to': to,
          }));

  /// Oldest first.
  Future<MyResponse<dynamic, dynamic>> getFiscalYears({required String companyId}) => callAPI((client) => client
      .from('fiscal_years')
      .select('id, start_date, end_date, is_closed, closed_at')
      .eq('company_id', companyId)
      .order('start_date'));

  /// Posts the closing entries and locks the year.
  /// Returns `{"net_income": n, "entries": k}`.
  Future<MyResponse<dynamic, dynamic>> closeFiscalYear({
    required String companyId,
    required String fiscalYearId,
    required String capitalAccountId,
    required String incomeSummaryAccountId,
  }) =>
      callAPI((client) => client.rpc('close_fiscal_year', params: {
            'p_company_id': companyId,
            'p_fiscal_year_id': fiscalYearId,
            'p_capital_account_id': capitalAccountId,
            'p_income_summary_account_id': incomeSummaryAccountId,
          }));
}
