import '../domain/sale.dart';

/// Sales storage interface. The Supabase version reads the `sales`,
/// `sale_items`, `payments` and `refunds` tables; writes go through RPCs.
abstract interface class SalesRepository {
  Future<Sale?> byId(String id);

  Future<List<Sale>> list();

  Future<List<Refund>> refundsFor(String saleId);

  bool hasSales(String productId);
}

/// Demo-mode storage. Only [SalesService] writes to it.
class InMemorySalesRepository implements SalesRepository {
  final _sales = <String, Sale>{};
  final _order = <String>[];
  final _refunds = <String, Refund>{};
  final _keys = <String, String>{}; // idempotency key → sale or refund id
  final _counters = <String, int>{};
  final _soldProducts = <String>{};

  @override
  Future<Sale?> byId(String id) async => _sales[id];

  @override
  Future<List<Sale>> list() async => [for (final id in _order.reversed) _sales[id]!];

  @override
  Future<List<Refund>> refundsFor(String saleId) async =>
      _refunds.values.where((r) => r.saleId == saleId).toList()
        ..sort((a, b) => a.refundNo.compareTo(b.refundNo));

  @override
  bool hasSales(String productId) => _soldProducts.contains(productId);

  String? idForKey(String key) => _keys[key];

  Refund? refundById(String id) => _refunds[id];

  /// Next number in a series, e.g. `S-000001`.
  String nextNumber(String prefix) {
    final n = (_counters[prefix] ?? 0) + 1;
    _counters[prefix] = n;
    return '$prefix-${n.toString().padLeft(6, '0')}';
  }

  void insertSale(Sale sale, String idempotencyKey) {
    _sales[sale.id] = sale;
    _order.add(sale.id);
    _keys[idempotencyKey] = sale.id;
    _soldProducts.addAll(sale.lines.map((l) => l.productId));
  }

  void updateSale(Sale sale, {String? idempotencyKey}) {
    _sales[sale.id] = sale;
    if (idempotencyKey != null) _keys[idempotencyKey] = sale.id;
  }

  void insertRefund(Refund refund, String idempotencyKey) {
    _refunds[refund.id] = refund;
    _keys[idempotencyKey] = refund.id;
  }
}
