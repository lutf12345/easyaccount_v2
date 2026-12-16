import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../../products/domain/product.dart';
import '../domain/sale.dart';
import '../domain/sale_calculator.dart';

/// Categories and products on the menu (archived products excluded).
class Menu {
  const Menu({required this.categories, required this.products});

  final List<ProductCategory> categories;
  final List<Product> products;

  ProductCategory? categoryOf(Product p) {
    for (final c in categories) {
      if (c.id == p.categoryId) return c;
    }
    return null;
  }

  /// Products in category order, then by name.
  List<Product> inCategory(String? categoryId) {
    final order = {for (final c in categories) c.id: c.sortOrder};
    return products
        .where((p) => categoryId == null || p.categoryId == categoryId)
        .toList()
      ..sort((a, b) {
        final byCat = (order[a.categoryId] ?? 0).compareTo(order[b.categoryId] ?? 0);
        return byCat != 0 ? byCat : a.name.compareTo(b.name);
      });
  }
}

final menuProvider = FutureProvider.autoDispose<Menu>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  final repo = ref.watch(productRepositoryProvider);
  return Menu(categories: await repo.categories(), products: await repo.products());
});

/// The order being rung up at the POS.
class Cart {
  const Cart({this.lines = const [], this.discount = OrderDiscount.none});

  final List<CartLine> lines;
  final OrderDiscount discount;

  bool get isEmpty => lines.isEmpty;

  int get itemCount => lines.fold(0, (s, l) => s + l.quantity);

  int quantityOf(String productId) =>
      lines.where((l) => l.productId == productId).fold(0, (s, l) => s + l.quantity);

  Cart copyWith({List<CartLine>? lines, OrderDiscount? discount}) =>
      Cart(lines: lines ?? this.lines, discount: discount ?? this.discount);

  List<SaleItemRequest> get items =>
      [for (final l in lines) SaleItemRequest(l.productId, l.quantity)];
}

class CartController extends Notifier<Cart> {
  @override
  Cart build() {
    ref.watch(currentShopIdProvider); // a cart never moves to another shop
    return const Cart();
  }

  void add(Product product, ProductCategory category) {
    final lines = [...state.lines];
    final i = lines.indexWhere((l) => l.productId == product.id);
    if (i >= 0) {
      lines[i] = _withQty(lines[i], lines[i].quantity + 1);
    } else {
      lines.add(CartLine(
        productId: product.id,
        productName: product.name,
        revenueAccountCode: category.revenueAccountCode,
        unitPrice: product.sellingPrice,
        quantity: 1,
      ));
    }
    state = state.copyWith(lines: lines);
  }

  void setQuantity(String productId, int quantity) {
    state = state.copyWith(lines: [
      for (final l in state.lines)
        if (l.productId != productId)
          l
        else if (quantity > 0)
          _withQty(l, quantity),
    ]);
  }

  /// Brings cart prices and names up to date with [menu] and drops items
  /// that were removed or marked unavailable, so the total shown is what
  /// the sale will record.
  void reprice(List<Product> menu) {
    final byId = {for (final p in menu) p.id: p};
    final lines = [
      for (final l in state.lines)
        if (byId[l.productId] case final p? when p.isAvailable && !p.isArchived)
          CartLine(
            productId: l.productId,
            productName: p.name,
            revenueAccountCode: l.revenueAccountCode,
            unitPrice: p.sellingPrice,
            quantity: l.quantity,
          ),
    ];
    state = state.copyWith(lines: lines);
  }

  void setDiscount(OrderDiscount discount) => state = state.copyWith(discount: discount);

  void clear() => state = const Cart();

  static CartLine _withQty(CartLine l, int q) => CartLine(
        productId: l.productId,
        productName: l.productName,
        revenueAccountCode: l.revenueAccountCode,
        unitPrice: l.unitPrice,
        quantity: q,
      );
}

final cartProvider = NotifierProvider<CartController, Cart>(CartController.new);

/// Cart totals before a payment method is chosen (no cash rounding), or
/// the error that stops checkout, such as a discount larger than the order.
typedef CartTotals = ({SaleTotals? totals, String? error});

CartTotals totalsFor(Cart cart, TaxSettings tax,
    {PaymentMethod method = PaymentMethod.card}) {
  if (cart.isEmpty) return (totals: null, error: null);
  try {
    return (
      totals: calculateSale(cart.lines, discount: cart.discount, tax: tax, method: method),
      error: null,
    );
  } on SaleCalculationError catch (e) {
    return (totals: null, error: e.message);
  }
}

/// One sale with its refunds, kept fresh after voids and refunds.
typedef SaleDetail = ({Sale sale, List<Refund> refunds});

final saleDetailProvider = FutureProvider.autoDispose.family<SaleDetail, String>((ref, id) async {
  ref.watch(dataRevisionProvider);
  final service = ref.watch(salesServiceProvider);
  final sale = await ref.watch(salesRepositoryProvider).byId(id);
  if (sale == null) throw const SaleException(SaleErrorCode.notFound, 'Sale not found.');
  return (sale: sale, refunds: await service.refundsFor(id));
});

/// Which sales the history list shows.
enum HistoryRange {
  today('Today'),
  week('Last 7 days'),
  all('All');

  const HistoryRange(this.label);

  final String label;

  DateTime? from(DateTime now) => switch (this) {
        HistoryRange.today => dateOnly(now),
        HistoryRange.week => dateOnly(now).subtract(const Duration(days: 6)),
        HistoryRange.all => null,
      };
}
