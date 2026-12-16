import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/my_response.dart';
import '../../model/sales/sales_models.dart';
import '../../model/shop/payment_method_model.dart';
import '../../repository/account_repository.dart';
import '../../repository/sales_repository.dart';
import '../../repository/shop_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'pos_state.dart';

/// The Sell tab: ring up a sale (menu → cart → payment), today's sales,
/// void / refund, card payouts. Owned by the page.
class PosViewModel extends BaseViewModel {
  PosViewModel({
    required this.companyId,
    DateTime Function()? clock,
    SalesRepository? salesRepository,
    ShopRepository? shopRepository,
    AccountRepository? accountRepository,
  })  : _clock = clock ?? DateTime.now,
        _sales = salesRepository ?? SalesRepository(),
        _shop = shopRepository ?? ShopRepository(),
        _accounts = accountRepository ?? AccountRepository();

  final String companyId;
  final DateTime Function() _clock;
  final SalesRepository _sales;
  final ShopRepository _shop;
  final AccountRepository _accounts;

  PosState _state = const PosState();
  PosState get state => _state;

  DateTime get today => Dates.dateOnly(_clock());

  void _updateState(PosState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Menu, payment methods and accounts, then today's sales.
  Future<void> start() async {
    _updateState(_state.copyWith(isLoading: true));
    final (categories, products, methods, accounts) = await (
      _sales.getCategories(companyId: companyId),
      _sales.getProducts(companyId: companyId),
      _shop.getPaymentMethods(companyId: companyId),
      _accounts.getAccounts(companyId: companyId),
    ).wait;
    final failed = <MyResponse<dynamic, dynamic>>[categories, products, methods, accounts]
        .where((r) => !r.isComplete)
        .firstOrNull;
    if (failed != null) {
      _state = _state.copyWith(isLoading: false);
      notify(failed);
      return;
    }
    final active = [for (final p in products.data ?? const <ProductModel>[]) if (p.isActive) p];
    // The menu may have changed under an open order: drop products that are
    // now inactive and take the current name and price for the rest.
    final byId = {for (final p in active) p.id: p};
    final cart = [
      for (final l in _state.cart)
        if (byId[l.product.id] case final p?) CartLine(product: p, qty: l.qty),
    ];
    final subtotal = cart.fold(0, (s, l) => s + l.total);
    _state = _state.copyWith(
      categories: [for (final c in categories.data ?? const <ProductCategoryModel>[]) if (c.isActive) c],
      products: active,
      methods: [for (final m in methods.data ?? const <PaymentMethodModel>[]) if (m.isActive) m],
      accounts: accounts.data,
      cart: cart,
      discount: _state.discount.clamp(0, subtotal),
    );
    await loadToday();
  }

  Future<void> loadToday() async {
    _updateState(_state.copyWith(isLoading: true));
    final res = await _sales.getSales(companyId: companyId, from: today, to: today);
    if (res.isComplete) {
      _updateState(_state.copyWith(isLoading: false, todaySales: res.data));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(res);
    }
  }

  void showCategory(String? id) => _updateState(_state.copyWith(categoryId: id, clearCategory: id == null));

  // ---------------------------------------------------------------- cart
  void add(ProductModel p) => setQty(p, _state.qtyOf(p.id) + 1);

  void remove(ProductModel p) => setQty(p, _state.qtyOf(p.id) - 1);

  /// 0 takes it out of the cart. Keeps the order products were added in.
  void setQty(ProductModel p, int qty) {
    final cart = [..._state.cart];
    final i = cart.indexWhere((l) => l.product.id == p.id);
    if (qty <= 0) {
      if (i >= 0) cart.removeAt(i);
    } else if (i >= 0) {
      cart[i] = CartLine(product: p, qty: qty);
    } else {
      cart.add(CartLine(product: p, qty: qty));
    }
    final subtotal = cart.fold(0, (s, l) => s + l.total);
    _updateState(_state.copyWith(cart: cart, discount: _state.discount.clamp(0, subtotal)));
  }

  void setDiscount(int cents) => _updateState(_state.copyWith(discount: cents.clamp(0, _state.subtotal)));

  void clearCart() => _updateState(_state.copyWith(cart: const [], discount: 0, payments: const [], tendered: 0));

  // ------------------------------------------------------------ checkout
  /// Starts paying: the whole total on the first method (cash).
  void startCheckout() {
    final first = _state.methods.firstOrNull;
    _updateState(_state.copyWith(
      payments: first == null || _state.total == 0 ? const [] : [PaymentLine(method: first, amount: _state.total)],
      tendered: 0,
    ));
  }

  /// Pays everything with one method.
  void payAllWith(PaymentMethodModel method) =>
      _updateState(_state.copyWith(payments: [PaymentLine(method: method, amount: _state.total)], tendered: 0));

  /// Split: adds [method] at 0; the amount typed for it comes off the first
  /// line, which always takes whatever is left.
  void addPayment(PaymentMethodModel method) {
    if (_state.payments.any((p) => p.method.id == method.id)) return;
    _updateState(_state.copyWith(payments: [..._state.payments, PaymentLine(method: method, amount: 0)]));
  }

  /// Sets line [index]; for a split line, the first line becomes the rest.
  void setPaymentAmount(int index, int cents) {
    final payments = [..._state.payments];
    if (index < 0 || index >= payments.length) return;
    payments[index] = PaymentLine(method: payments[index].method, amount: cents);
    if (index > 0) {
      final others = payments.skip(1).fold(0, (s, p) => s + p.amount);
      payments[0] = PaymentLine(method: payments[0].method, amount: (_state.total - others).clamp(0, _state.total));
    }
    _updateState(_state.copyWith(payments: payments));
  }

  /// Removes a split line; its amount goes back to the first line.
  void removePayment(int index) {
    if (index <= 0 || index >= _state.payments.length) return;
    final payments = [..._state.payments]..removeAt(index);
    final others = payments.skip(1).fold(0, (s, p) => s + p.amount);
    payments[0] = PaymentLine(method: payments[0].method, amount: (_state.total - others).clamp(0, _state.total));
    _updateState(_state.copyWith(payments: payments));
  }

  /// Cash handed over, for working out change.
  void setTendered(int cents) => _updateState(_state.copyWith(tendered: cents));

  /// Records the sale. On success the cart empties and today's list reloads;
  /// the result (sale number, total) is returned for the receipt.
  Future<MyResponse<RecordedSale, dynamic>> checkout({String? note}) async {
    if (!_state.canCharge) return MyResponse.error(S.current.errorSalePayments);
    _updateState(_state.copyWith(isSaving: true));
    final res = await _sales.recordSale(
      companyId: companyId,
      date: today,
      cart: _state.cart,
      discount: _state.discount,
      payments: _state.payments,
      note: note,
    );
    _state = _state.copyWith(isSaving: false);
    if (res.isComplete) {
      clearCart();
      await loadToday();
    } else {
      notify(res);
    }
    return res;
  }

  // ------------------------------------------------------- after the sale
  Future<MyResponse<void, dynamic>> voidSale(SaleModel sale, String reason) =>
      _act(() => _sales.voidSale(saleId: sale.id, date: _laterOf(sale.date), reason: reason));

  Future<MyResponse<void, dynamic>> refundSale(SaleModel sale, String reason, String cashAccountId) => _act(
      () => _sales.refundSale(saleId: sale.id, date: _laterOf(sale.date), reason: reason, cashAccountId: cashAccountId));

  Future<MyResponse<void, dynamic>> cardPayout({required int received, required int fee, required String bankAccountId}) =>
      _act(() => _sales.recordCardPayout(
          companyId: companyId, date: today, received: received, fee: fee, bankAccountId: bankAccountId));

  DateTime _laterOf(DateTime d) => today.isBefore(d) ? d : today;

  Future<MyResponse<void, dynamic>> _act(Future<MyResponse<void, dynamic>> Function() action) async {
    _updateState(_state.copyWith(isSaving: true));
    final res = await action();
    _state = _state.copyWith(isSaving: false);
    if (res.isComplete) {
      await loadToday();
    } else {
      notify(res);
    }
    return res;
  }
}
