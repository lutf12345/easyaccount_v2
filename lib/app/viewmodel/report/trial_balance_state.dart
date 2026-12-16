part of 'trial_balance_view_model.dart';

/// Which entries of the as-at date's fiscal year are included.
enum TrialBalanceMode {
  /// Before this year's adjusting and closing entries.
  unadjusted(includeAdjusting: false, includeClosing: false),

  /// After adjusting entries, before closing entries.
  adjusted(includeAdjusting: true, includeClosing: false),

  /// After closing entries: only permanent accounts remain.
  postClosing(includeAdjusting: true, includeClosing: true);

  const TrialBalanceMode({required this.includeAdjusting, required this.includeClosing});

  final bool includeAdjusting;
  final bool includeClosing;
}

class TrialBalanceState {
  const TrialBalanceState({
    required this.asOf,
    this.mode = TrialBalanceMode.adjusted,
    this.hideZero = true,
    this.model,
    this.isLoading = false,
  });

  final DateTime asOf;

  final TrialBalanceMode mode;

  /// Hide accounts whose activity nets to zero.
  final bool hideZero;
  final TrialBalanceModel? model;
  final bool isLoading;

  List<TrialBalanceRow> get visibleRows {
    final rows = model?.rows ?? const <TrialBalanceRow>[];
    return hideZero ? rows.where((r) => r.balance != 0).toList() : rows;
  }

  TrialBalanceState copyWith({
    DateTime? asOf,
    TrialBalanceMode? mode,
    bool? hideZero,
    TrialBalanceModel? model,
    bool? isLoading,
  }) =>
      TrialBalanceState(
        asOf: asOf ?? this.asOf,
        mode: mode ?? this.mode,
        hideZero: hideZero ?? this.hideZero,
        model: model ?? this.model,
        isLoading: isLoading ?? this.isLoading,
      );
}
