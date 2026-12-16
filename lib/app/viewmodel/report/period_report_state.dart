part of 'period_report_view_model.dart';

class PeriodReportState {
  const PeriodReportState({
    required this.years,
    required this.year,
    required this.asOf,
    this.worksheet,
    this.statements,
    this.cashFlow,
    this.isLoading = false,
  });

  /// Newest first.
  final List<FiscalYearModel> years;
  final FiscalYearModel year;

  /// Within [year].
  final DateTime asOf;
  final WorksheetModel? worksheet;
  final FinancialStatements? statements;

  /// From the start of [year] to [asOf].
  final CashFlowStatement? cashFlow;
  final bool isLoading;

  PeriodReportState copyWith({
    List<FiscalYearModel>? years,
    FiscalYearModel? year,
    DateTime? asOf,
    WorksheetModel? worksheet,
    FinancialStatements? statements,
    CashFlowStatement? cashFlow,
    bool? isLoading,
  }) =>
      PeriodReportState(
        years: years ?? this.years,
        year: year ?? this.year,
        asOf: asOf ?? this.asOf,
        worksheet: worksheet ?? this.worksheet,
        statements: statements ?? this.statements,
        cashFlow: cashFlow ?? this.cashFlow,
        isLoading: isLoading ?? this.isLoading,
      );
}
