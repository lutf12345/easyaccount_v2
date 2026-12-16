import '../../model/account/account_model.dart';
import '../../model/shop/payment_method_model.dart';
import '../../repository/account_repository.dart';
import '../../repository/shop_repository.dart';
import '../base_view_model.dart';

part 'payment_methods_state.dart';

/// Payment methods: switch them on or off and choose where the money lands.
/// Owned by the page.
class PaymentMethodsViewModel extends BaseViewModel {
  PaymentMethodsViewModel({
    required this.companyId,
    AccountRepository? accountRepository,
    ShopRepository? shopRepository,
  })  : _accounts = accountRepository ?? AccountRepository(),
        _shop = shopRepository ?? ShopRepository();

  final String companyId;
  final AccountRepository _accounts;
  final ShopRepository _shop;

  PaymentMethodsState _state = const PaymentMethodsState();
  PaymentMethodsState get state => _state;

  void _updateState(PaymentMethodsState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final (methods, accounts) = await (
      _shop.getPaymentMethods(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
    ).wait;
    if (methods.isComplete && accounts.isComplete) {
      _updateState(_state.copyWith(
        isLoading: false,
        methods: methods.data ?? const [],
        // Money lands in a current asset: cash, bank or a clearing account.
        accounts: [
          for (final a in accounts.data ?? const <AccountModel>[])
            if (a.subtype == AccountSubtype.currentAsset && a.isActive && !a.isContra) a,
        ],
      ));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(methods.isComplete ? accounts : methods);
    }
  }

  Future<void> setActive(PaymentMethodModel method, bool isActive) =>
      _save(method.copyWith(isActive: isActive));

  Future<void> setAccount(PaymentMethodModel method, String accountId) =>
      _save(method.copyWith(accountId: accountId));

  Future<void> _save(PaymentMethodModel changed) async {
    _updateState(_state.copyWith(savingId: changed.id));
    final res = await _shop.updatePaymentMethod(changed);
    final saved = res.data;
    if (res.isComplete && saved != null) {
      _updateState(_state.copyWith(
        savingId: '',
        methods: [for (final m in _state.methods) m.id == saved.id ? saved : m],
      ));
    } else {
      _state = _state.copyWith(savingId: '');
      notify(res);
    }
  }
}
