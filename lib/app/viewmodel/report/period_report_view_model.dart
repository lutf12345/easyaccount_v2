import '../../model/report/statement_models.dart';
import '../../repository/report_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'period_report_state.dart';

/// Worksheet and financial statements for a fiscal year up to a date.
/// Owned by each page.
///
/// Loads three trial balances: unadjusted and adjusted as at [asOf] (both
/// before this year's closing entries), and everything up to the day before
/// the year starts (opening equity); plus the year-to-date cash flows.
class PeriodReportViewModel extends BaseViewModel {
  PeriodReportViewModel({
    required this.companyId,
    required this.fiscalYearStartMonth,
    DateTime? today,
    ReportRepository? repository,
  })  : _today = Dates.dateOnly(today ?? DateTime.now()),
        _repository = repository ?? ReportRepository() {
    final current = FiscalYearModel.containing(_today, fiscalYearStartMonth);
    _state = PeriodReportState(years: [current], year: current, asOf: _today);
  }

  final String companyId;
  final int fiscalYearStartMonth;
  final DateTime _today;
  final ReportRepository _repository;

  late PeriodReportState _state;
  PeriodReportState get state => _state;

  void _updateState(PeriodReportState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Fiscal years from the server (plus the current one if it has no
  /// entries yet), newest selected, then the reports.
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final res = await _repository.getFiscalYears(companyId: companyId);
    if (!res.isComplete) {
      _state = _state.copyWith(isLoading: false);
      notify(res);
      return;
    }
    final years = [...?res.data];
    final current = FiscalYearModel.containing(_today, fiscalYearStartMonth);
    if (!years.any((y) => y.contains(_today))) years.add(current);
    years.sort((a, b) => b.start.compareTo(a.start)); // newest first
    final year = years.firstWhere((y) => y.contains(_today), orElse: () => years.first);
    _state = _state.copyWith(years: years, year: year, asOf: _clampToYear(_today, year));
    await load();
  }

  Future<void> selectYear(FiscalYearModel year) async {
    // A past year opens at its last day; the current one at today.
    _updateState(_state.copyWith(year: year, asOf: _clampToYear(_today, year)));
    await load();
  }

  Future<void> setAsOf(DateTime date) async {
    _updateState(_state.copyWith(asOf: _clampToYear(Dates.dateOnly(date), _state.year)));
    await load();
  }

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final (year, asOf) = (_state.year, _state.asOf);

    final (unadjusted, adjusted, opening, cashFlow) = await (
      _repository.getTrialBalance(companyId: companyId, asOf: asOf, includeAdjusting: false, includeClosing: false),
      _repository.getTrialBalance(companyId: companyId, asOf: asOf, includeClosing: false),
      _repository.getTrialBalance(companyId: companyId, asOf: year.start.subtract(const Duration(days: 1))),
      _repository.getCashFlow(companyId: companyId, from: year.start, to: asOf),
    ).wait;
    if (year != _state.year || asOf != _state.asOf) return; // superseded

    final (u, a, o, c) = (unadjusted.data, adjusted.data, opening.data, cashFlow.data);
    if (u != null && a != null && o != null && c != null) {
      _updateState(_state.copyWith(
        isLoading: false,
        worksheet: WorksheetModel(unadjusted: u, adjusted: a),
        statements: FinancialStatements(adjusted: a, opening: o),
        cashFlow: c,
      ));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify([unadjusted, adjusted, opening, cashFlow].firstWhere((r) => !r.isComplete));
    }
  }

  static DateTime _clampToYear(DateTime d, FiscalYearModel y) =>
      d.isBefore(y.start) ? y.start : (d.isAfter(y.end) ? y.end : d);
}
