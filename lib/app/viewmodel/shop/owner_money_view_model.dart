import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/shop_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'owner_money_state.dart';

/// One line of the "what this records in the books" preview.
class EntryPreviewLine {
  const EntryPreviewLine({required this.accountName, this.debit = 0, this.credit = 0});

  final String accountName;
  final int debit;
  final int credit;
}

/// The owner puts money into the shop or takes money out for personal use.
/// Owned by the page.
class OwnerMoneyViewModel extends BaseViewModel {
  OwnerMoneyViewModel({
    required this.companyId,
    required OwnerMoneyKind kind,
    DateTime? today,
    AccountRepository? accountRepository,
    ShopRepository? shopRepository,
  })  : _accounts = accountRepository ?? AccountRepository(),
        _shop = shopRepository ?? ShopRepository(),
        _state = OwnerMoneyState(kind: kind, date: Dates.dateOnly(today ?? DateTime.now()));

  final String companyId;
  final AccountRepository _accounts;
  final ShopRepository _shop;

  OwnerMoneyState _state;
  OwnerMoneyState get state => _state;

  void _updateState(OwnerMoneyState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Loads the cash and bank accounts (and Capital / Drawings for the preview).
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final res = await _accounts.getAccounts(companyId: companyId);
    if (!res.isComplete) {
      _state = _state.copyWith(isLoading: false);
      notify(res);
      return;
    }
    final accounts = res.data ?? const [];
    final cash = [for (final a in accounts) if (a.isCash && a.isActive) a];
    _updateState(_state.copyWith(
      isLoading: false,
      cashAccounts: cash,
      cashAccountId: cash.where((a) => a.systemKey == 'cash_drawer').firstOrNull?.id ?? cash.firstOrNull?.id,
      capitalName: accounts.where((a) => a.systemKey == 'capital').firstOrNull?.name,
      drawingsName: accounts.where((a) => a.systemKey == 'drawings').firstOrNull?.name,
    ));
  }

  void setKind(OwnerMoneyKind kind) => _updateState(_state.copyWith(kind: kind));
  void setAmount(int cents) => _updateState(_state.copyWith(amount: cents));
  void setCashAccount(String id) => _updateState(_state.copyWith(cashAccountId: id));
  void setDate(DateTime date) => _updateState(_state.copyWith(date: Dates.dateOnly(date)));

  /// Records it. [description] is the note, or the plain default for the
  /// kind. Returns the result so the page can close on success.
  Future<MyResponse<String, dynamic>> save(String description) async {
    final cashAccountId = _state.cashAccountId;
    if (!_state.canSave || cashAccountId == null) return MyResponse.error(S.current.validationAmount);
    _updateState(_state.copyWith(isSaving: true));
    final res = await _shop.recordOwnerTransaction(
      companyId: companyId,
      kind: _state.kind,
      amount: _state.amount,
      cashAccountId: cashAccountId,
      date: _state.date,
      description: description,
    );
    _state = _state.copyWith(isSaving: false);
    notify(res);
    return res;
  }
}
