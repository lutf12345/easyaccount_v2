part of 'year_end_closing_view_model.dart';

class YearEndClosingState {
  static const Object _sentinel = Object();

  const YearEndClosingState({
    this.years = const [],
    this.year,
    this.equityAccounts = const [],
    this.capitalAccountId,
    this.incomeSummaryAccountId,
    this.preview,
    this.lastClosed,
    this.isLoading = false,
    this.isClosing = false,
  });

  /// Oldest first, as stored.
  final List<FiscalYearModel> years;

  /// The open year to close; null when every year is closed.
  final FiscalYearModel? year;

  /// Credit-normal equity accounts: candidates for Capital / Income Summary.
  final List<AccountModel> equityAccounts;
  final String? capitalAccountId;
  final String? incomeSummaryAccountId;

  /// The year's statements before closing.
  final FinancialStatements? preview;

  /// The year closed in this visit, for the success panel.
  final FiscalYearModel? lastClosed;
  final bool isLoading;
  final bool isClosing;

  List<FiscalYearModel> get openYears => years.where((y) => !y.isClosed && y.id != null).toList();

  bool get canClose =>
      year != null &&
      capitalAccountId != null &&
      incomeSummaryAccountId != null &&
      capitalAccountId != incomeSummaryAccountId &&
      preview != null &&
      !isLoading &&
      !isClosing;

  YearEndClosingState copyWith({
    List<FiscalYearModel>? years,
    FiscalYearModel? year,
    bool clearYear = false,
    List<AccountModel>? equityAccounts,
    String? capitalAccountId,
    String? incomeSummaryAccountId,
    Object? preview = _sentinel,
    FiscalYearModel? lastClosed,
    bool? isLoading,
    bool? isClosing,
  }) =>
      YearEndClosingState(
        years: years ?? this.years,
        year: clearYear ? null : (year ?? this.year),
        equityAccounts: equityAccounts ?? this.equityAccounts,
        capitalAccountId: capitalAccountId ?? this.capitalAccountId,
        incomeSummaryAccountId: incomeSummaryAccountId ?? this.incomeSummaryAccountId,
        preview: identical(preview, _sentinel) ? this.preview : preview as FinancialStatements?,
        lastClosed: lastClosed ?? this.lastClosed,
        isLoading: isLoading ?? this.isLoading,
        isClosing: isClosing ?? this.isClosing,
      );
}
