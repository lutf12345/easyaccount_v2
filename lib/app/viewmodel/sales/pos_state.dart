part of 'pos_view_model.dart';

class PosState {
  const PosState({
    this.categories = const [],
    this.products = const [],
    this.methods = const [],
    this.accounts = const [],
    this.categoryId,
    this.cart = const [],
    this.discount = 0,
    this.payments = const [],
    this.tendered = 0,
    this.todaySales = const [],
    this.isLoading = false,
    this.isSaving = false,
  });

  final List<ProductCategoryModel> categories;

  /// Active products only.
  final List<ProductModel> products;

  /// Active payment methods only.
  final List<PaymentMethodModel> methods;
  final List<AccountModel> accounts;

  /// Category filter on the menu; null shows everything.
  final String? categoryId;
  final List<CartLine> cart;

  /// Sen, never above the subtotal.
  final int discount;
  final List<PaymentLine> payments;

  /// Cash handed over by the customer.
  final int tendered;

  /// Newest first.
  final List<SaleModel> todaySales;
  final bool isLoading;
  final bool isSaving;

  List<ProductModel> get menu =>
      categoryId == null ? products : [for (final p in products) if (p.categoryId == categoryId) p];

  int qtyOf(String productId) => cart.where((l) => l.product.id == productId).firstOrNull?.qty ?? 0;
  int get itemCount => cart.fold(0, (s, l) => s + l.qty);
  int get subtotal => cart.fold(0, (s, l) => s + l.total);
  int get total => subtotal - discount;

  int get paid => payments.fold(0, (s, p) => s + p.amount);

  /// Still to pay; negative when overpaid.
  int get remaining => total - paid;

  int get cashPart => payments.where((p) => p.method.kind == PaymentKind.cash).fold(0, (s, p) => s + p.amount);

  /// Change to give back from the cash handed over (0 if not entered).
  int get change => tendered > cashPart ? tendered - cashPart : 0;

  /// Everything paid (zero lines are ignored), and enough cash handed over
  /// if the cash given was entered.
  bool get canCharge =>
      cart.isNotEmpty && remaining == 0 && !isSaving && (tendered == 0 || tendered >= cashPart);

  /// Today's completed sales, after refunds are taken off.
  int get todayTotal =>
      todaySales.where((s) => s.status == SaleStatus.completed).fold(0, (sum, s) => sum + s.total);

  List<AccountModel> get cashAccounts => [for (final a in accounts) if (a.isCash && a.isActive) a];
  AccountModel? accountOf(String id) => accounts.where((a) => a.id == id).firstOrNull;
  AccountModel? accountByKey(String key) => accounts.where((a) => a.systemKey == key).firstOrNull;
  PaymentMethodModel? methodOf(String id) => methods.where((m) => m.id == id).firstOrNull;

  PosState copyWith({
    List<ProductCategoryModel>? categories,
    List<ProductModel>? products,
    List<PaymentMethodModel>? methods,
    List<AccountModel>? accounts,
    String? categoryId,
    bool clearCategory = false,
    List<CartLine>? cart,
    int? discount,
    List<PaymentLine>? payments,
    int? tendered,
    List<SaleModel>? todaySales,
    bool? isLoading,
    bool? isSaving,
  }) =>
      PosState(
        categories: categories ?? this.categories,
        products: products ?? this.products,
        methods: methods ?? this.methods,
        accounts: accounts ?? this.accounts,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        cart: cart ?? this.cart,
        discount: discount ?? this.discount,
        payments: payments ?? this.payments,
        tendered: tendered ?? this.tendered,
        todaySales: todaySales ?? this.todaySales,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
      );
}
