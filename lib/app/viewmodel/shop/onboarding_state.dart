part of 'onboarding_view_model.dart';

class OnboardingState {
  const OnboardingState({
    required this.openingDate,
    this.step = 0,
    this.paymentKinds = const {PaymentKind.cash, PaymentKind.duitnowQr},
    this.amounts = const {},
    this.accountIds = const {},
    this.isLoading = false,
    this.isSaving = false,
  });

  /// 0 payments, 1 money, 2 things owned, 3 debts and summary.
  final int step;
  final Set<PaymentKind> paymentKinds;

  /// The date the opening balances are recorded on.
  final DateTime openingDate;

  /// Sen, on the account's normal side.
  final Map<OpeningField, int> amounts;

  /// Questions whose account exists in the chart; others are hidden.
  final Map<OpeningField, String> accountIds;
  final bool isLoading;
  final bool isSaving;

  int amountOf(OpeningField f) => amounts[f] ?? 0;

  int _total(OpeningGroup g) =>
      OpeningField.values.where((f) => f.group == g && accountIds.containsKey(f)).fold(0, (s, f) => s + amountOf(f));

  int get money => _total(OpeningGroup.money);
  int get owned => _total(OpeningGroup.owned);
  int get owed => _total(OpeningGroup.owed);

  /// What the owner has put in so far: everything the shop has, less what
  /// it owes. Becomes the opening Capital.
  int get capital => money + owned - owed;

  List<OpeningField> fields(OpeningGroup g) =>
      [for (final f in OpeningField.values) if (f.group == g && accountIds.containsKey(f)) f];

  OnboardingState copyWith({
    int? step,
    Set<PaymentKind>? paymentKinds,
    DateTime? openingDate,
    Map<OpeningField, int>? amounts,
    Map<OpeningField, String>? accountIds,
    bool? isLoading,
    bool? isSaving,
  }) =>
      OnboardingState(
        step: step ?? this.step,
        paymentKinds: paymentKinds ?? this.paymentKinds,
        openingDate: openingDate ?? this.openingDate,
        amounts: amounts ?? this.amounts,
        accountIds: accountIds ?? this.accountIds,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
