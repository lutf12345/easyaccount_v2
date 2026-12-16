part of 'ledger_view_model.dart';

class LedgerState {
  static const Object _sentinel = Object();

  const LedgerState({
    required this.from,
    required this.to,
    this.accountId,
    this.accounts = const [],
    this.ledger,
    this.isLoading = false,
    this.tAccount = false,
  });

  final String? accountId;
  final DateTime from;
  final DateTime to;

  /// Every account, inactive ones too: their history still matters.
  final List<AccountModel> accounts;

  /// Null until an account is chosen and loaded.
  final LedgerModel? ledger;
  final bool isLoading;

  /// Show the T-account (Dr | Cr) instead of the running-balance table.
  final bool tAccount;

  AccountModel? get account {
    for (final a in accounts) {
      if (a.id == accountId) return a;
    }
    return null;
  }

  LedgerState copyWith({
    Object? accountId = _sentinel,
    DateTime? from,
    DateTime? to,
    List<AccountModel>? accounts,
    Object? ledger = _sentinel,
    bool? isLoading,
    bool? tAccount,
  }) =>
      LedgerState(
        accountId: identical(accountId, _sentinel) ? this.accountId : accountId as String?,
        from: from ?? this.from,
        to: to ?? this.to,
        accounts: accounts ?? this.accounts,
        ledger: identical(ledger, _sentinel) ? this.ledger : ledger as LedgerModel?,
        isLoading: isLoading ?? this.isLoading,
        tAccount: tAccount ?? this.tAccount,
      );
}
