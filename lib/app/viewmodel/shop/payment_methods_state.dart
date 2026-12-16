part of 'payment_methods_view_model.dart';

class PaymentMethodsState {
  const PaymentMethodsState({
    this.methods = const [],
    this.accounts = const [],
    this.isLoading = false,
    this.savingId = '',
  });

  final List<PaymentMethodModel> methods;

  /// Accounts a method's money can land in.
  final List<AccountModel> accounts;
  final bool isLoading;

  /// The method being saved, or empty.
  final String savingId;

  PaymentMethodsState copyWith({
    List<PaymentMethodModel>? methods,
    List<AccountModel>? accounts,
    bool? isLoading,
    String? savingId,
  }) =>
      PaymentMethodsState(
        methods: methods ?? this.methods,
        accounts: accounts ?? this.accounts,
        isLoading: isLoading ?? this.isLoading,
        savingId: savingId ?? this.savingId,
      );
}
