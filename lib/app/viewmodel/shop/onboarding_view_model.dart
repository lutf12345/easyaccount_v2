import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/my_response.dart';
import '../../model/shop/payment_method_model.dart';
import '../../repository/account_repository.dart';
import '../../repository/shop_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'onboarding_state.dart';

/// One question on the "what does the shop start with" steps: an amount for
/// one account of the starter chart, found by system key or code.
/// Stock is not asked here: each item's starting stock is entered on the
/// Stock tab, so quantities and value stay together.
enum OpeningField {
  cashDrawer(OpeningGroup.money, systemKey: 'cash_drawer'),
  bank(OpeningGroup.money, systemKey: 'bank'),
  kitchenEquipment(OpeningGroup.owned, code: '1500'),
  furniture(OpeningGroup.owned, code: '1600'),
  vehicles(OpeningGroup.owned, code: '1700'),
  posHardware(OpeningGroup.owned, code: '1800'),
  renovation(OpeningGroup.owned, code: '1850'),
  suppliers(OpeningGroup.owed, systemKey: 'payables'),
  shortTermLoan(OpeningGroup.owed, code: '2400'),
  bankLoan(OpeningGroup.owed, code: '2500');

  const OpeningField(this.group, {this.systemKey, this.code});

  final OpeningGroup group;
  final String? systemKey;
  final String? code;

  bool matches(AccountModel a) => systemKey != null ? a.systemKey == systemKey : a.code == code;
}

enum OpeningGroup { money, owned, owed }

/// The setup questions after creating the company: how customers pay, and
/// what the shop already has and owes. Finishing posts one opening entry
/// balanced against Capital. Owned by the page.
class OnboardingViewModel extends BaseViewModel {
  OnboardingViewModel({
    required this.companyId,
    required Future<void> Function() onFinished,
    DateTime? today,
    AccountRepository? accountRepository,
    ShopRepository? shopRepository,
  })  : _onFinished = onFinished,
        _accounts = accountRepository ?? AccountRepository(),
        _shop = shopRepository ?? ShopRepository(),
        _state = OnboardingState(openingDate: Dates.dateOnly(today ?? DateTime.now()));

  static const int stepCount = 4;

  final String companyId;
  final Future<void> Function() _onFinished;
  final AccountRepository _accounts;
  final ShopRepository _shop;

  OnboardingState _state;
  OnboardingState get state => _state;

  void _updateState(OnboardingState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Loads the chart to map each question to its account.
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final res = await _accounts.getAccounts(companyId: companyId);
    if (res.isComplete) {
      final accounts = res.data ?? const [];
      _updateState(_state.copyWith(
        isLoading: false,
        accountIds: {
          for (final f in OpeningField.values)
            if (accounts.where(f.matches).firstOrNull case final a?) f: a.id,
        },
      ));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(res);
    }
  }

  void next() => _updateState(_state.copyWith(step: (_state.step + 1).clamp(0, stepCount - 1)));
  void back() => _updateState(_state.copyWith(step: (_state.step - 1).clamp(0, stepCount - 1)));

  void togglePayment(PaymentKind kind) {
    final kinds = {..._state.paymentKinds};
    // Cash is always accepted: the cash drawer is where change comes from.
    if (kind == PaymentKind.cash) return;
    kinds.contains(kind) ? kinds.remove(kind) : kinds.add(kind);
    _updateState(_state.copyWith(paymentKinds: kinds));
  }

  void setAmount(OpeningField field, int cents) =>
      _updateState(_state.copyWith(amounts: {..._state.amounts, field: cents}));

  void setOpeningDate(DateTime date) => _updateState(_state.copyWith(openingDate: Dates.dateOnly(date)));

  Future<void> finish() async {
    if (_state.isSaving) return;
    _updateState(_state.copyWith(isSaving: true));
    final res = await _shop.completeOnboarding(
      companyId: companyId,
      openingDate: _state.openingDate,
      paymentKinds: _state.paymentKinds,
      balances: {
        for (final MapEntry(key: f, value: cents) in _state.amounts.entries)
          if (cents > 0 && _state.accountIds[f] != null) _state.accountIds[f]!: cents,
      },
    );
    if (res.isComplete) {
      await _onFinished(); // the company reloads as set up; the gate moves on
      _state = _state.copyWith(isSaving: false);
    } else {
      _state = _state.copyWith(isSaving: false);
      notify(res.error == null ? MyResponse.error(S.current.errorGeneric) : res);
    }
  }
}
