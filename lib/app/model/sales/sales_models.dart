import '../../utils/money.dart';
import '../shop/payment_method_model.dart';

/// A row of `product_categories`. Built-in ones have a [key] the app translates.
class ProductCategoryModel {
  const ProductCategoryModel({required this.id, required this.name, this.key, this.sort = 100, this.isActive = true});

  final String id;
  final String? key;
  final String name;
  final int sort;
  final bool isActive;

  static ProductCategoryModel? fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    if (name is! String) return null;
    final key = json['key'];
    final sort = json['sort'];
    return ProductCategoryModel(
      id: json['id']?.toString() ?? '',
      key: key is String && key.isNotEmpty ? key : null,
      name: name,
      sort: sort is int ? sort : 100,
      isActive: json['is_active'] != false,
    );
  }
}

/// A row of `products`: something on the menu.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.price,
    this.isActive = true,
    this.sort = 100,
  });

  final String id;
  final String categoryId;
  final String name;

  /// Sen.
  final int price;
  final bool isActive;
  final int sort;

  static ProductModel? fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final categoryId = json['category_id'];
    if (name is! String || categoryId is! String) return null;
    final sort = json['sort'];
    return ProductModel(
      id: json['id']?.toString() ?? '',
      categoryId: categoryId,
      name: name,
      price: Money.fromJson(json['price']),
      isActive: json['is_active'] != false,
      sort: sort is int ? sort : 100,
    );
  }
}

/// `sale_status` in Postgres.
enum SaleStatus {
  completed,
  voided,
  refunded;

  static SaleStatus fromJson(Object? value) => switch (value) {
        'voided' => voided,
        'refunded' => refunded,
        _ => completed,
      };
}

class SaleItemModel {
  const SaleItemModel({required this.productId, required this.name, required this.qty, required this.unitPrice});

  final String productId;
  final String name;
  final int qty;

  /// Sen, as sold.
  final int unitPrice;
  int get lineTotal => qty * unitPrice;

  static SaleItemModel fromJson(Map<String, dynamic> json) => SaleItemModel(
        productId: json['product_id']?.toString() ?? '',
        name: json['name'] is String ? json['name'] as String : '',
        qty: json['qty'] is int ? json['qty'] as int : 0,
        unitPrice: Money.fromJson(json['unit_price']),
      );
}

class SalePaymentModel {
  const SalePaymentModel({required this.paymentMethodId, required this.accountId, required this.amount});

  final String paymentMethodId;
  final String accountId;
  final int amount;

  static SalePaymentModel fromJson(Map<String, dynamic> json) => SalePaymentModel(
        paymentMethodId: json['payment_method_id']?.toString() ?? '',
        accountId: json['account_id']?.toString() ?? '',
        amount: Money.fromJson(json['amount']),
      );
}

/// A row of `sales` with its items and payments.
class SaleModel {
  const SaleModel({
    required this.id,
    required this.saleNo,
    required this.date,
    required this.soldAt,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.status,
    this.items = const [],
    this.payments = const [],
    this.note,
    this.undoReason,
  });

  final String id;
  final int saleNo;
  final DateTime date;
  final DateTime soldAt;
  final int subtotal;
  final int discount;
  final int total;
  final SaleStatus status;
  final List<SaleItemModel> items;
  final List<SalePaymentModel> payments;
  final String? note;

  /// Why it was voided or refunded.
  final String? undoReason;

  bool get isCompleted => status == SaleStatus.completed;
  int get itemCount => items.fold(0, (s, i) => s + i.qty);

  static SaleModel? fromJson(Map<String, dynamic> json) {
    final date = json['sale_date'] is String ? DateTime.tryParse(json['sale_date'] as String) : null;
    final soldAt = json['sold_at'] is String ? DateTime.tryParse(json['sold_at'] as String) : null;
    final no = json['sale_no'];
    if (date == null || no is! int) return null;
    List<Map<String, dynamic>> rows(Object? v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
    int lineNo(Map<String, dynamic> m) => m['line_no'] is int ? m['line_no'] as int : 0;
    String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
    return SaleModel(
      id: json['id']?.toString() ?? '',
      saleNo: no,
      date: date,
      soldAt: (soldAt ?? date).toLocal(),
      subtotal: Money.fromJson(json['subtotal']),
      discount: Money.fromJson(json['discount']),
      total: Money.fromJson(json['total']),
      status: SaleStatus.fromJson(json['status']),
      items: [for (final m in rows(json['sale_items'])..sort((a, b) => lineNo(a).compareTo(lineNo(b)))) SaleItemModel.fromJson(m)],
      payments: [
        for (final m in rows(json['sale_payments'])..sort((a, b) => lineNo(a).compareTo(lineNo(b))))
          SalePaymentModel.fromJson(m),
      ],
      note: text(json['note']),
      undoReason: text(json['undo_reason']),
    );
  }
}

/// One line of the cart being rung up.
class CartLine {
  const CartLine({required this.product, required this.qty});

  final ProductModel product;
  final int qty;
  int get total => product.price * qty;
}

/// One payment while checking out: how much by which method.
class PaymentLine {
  const PaymentLine({required this.method, required this.amount});

  final PaymentMethodModel method;

  /// Sen.
  final int amount;
}

/// What `record_sale` returned.
typedef RecordedSale = ({String id, int saleNo, int total});

/// `sales_report()` for a date range.
class SalesReportModel {
  const SalesReportModel({
    required this.from,
    required this.to,
    this.count = 0,
    this.gross = 0,
    this.discounts = 0,
    this.net = 0,
    this.refunds = 0,
    this.byDay = const [],
    this.byProduct = const [],
    this.byPayment = const [],
    this.byHour = const [],
  });

  final DateTime from;
  final DateTime to;
  final int count;

  /// Before discounts.
  final int gross;
  final int discounts;

  /// After discounts, refunded sales included.
  final int net;
  final int refunds;
  final List<({DateTime date, int count, int net})> byDay;

  /// Best sellers first.
  final List<({String productId, String name, int qty, int amount})> byProduct;
  final List<({String methodId, String name, PaymentKind? kind, int amount})> byPayment;

  /// Malaysia time.
  final List<({int hour, int count, int net})> byHour;

  /// What the shop kept: sales after discounts and refunds.
  int get kept => net - refunds;
  int get average => count == 0 ? 0 : (net / count).round();

  factory SalesReportModel.fromJson(Map<String, dynamic> json, {required DateTime from, required DateTime to}) {
    List<Map<String, dynamic>> rows(Object? v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
    int i(Object? v) => v is int ? v : (v is num ? v.round() : 0);
    return SalesReportModel(
      from: from,
      to: to,
      count: i(json['count']),
      gross: Money.fromJson(json['gross']),
      discounts: Money.fromJson(json['discounts']),
      net: Money.fromJson(json['net']),
      refunds: Money.fromJson(json['refunds']),
      byDay: [
        for (final r in rows(json['by_day']))
          if (r['date'] is String && DateTime.tryParse(r['date'] as String) != null)
            (date: DateTime.parse(r['date'] as String), count: i(r['count']), net: Money.fromJson(r['net'])),
      ],
      byProduct: [
        for (final r in rows(json['by_product']))
          (
            productId: r['product_id']?.toString() ?? '',
            name: r['name']?.toString() ?? '',
            qty: i(r['qty']),
            amount: Money.fromJson(r['amount']),
          ),
      ],
      byPayment: [
        for (final r in rows(json['by_payment']))
          (
            methodId: r['payment_method_id']?.toString() ?? '',
            name: r['name']?.toString() ?? '',
            kind: PaymentKind.tryFromJson(r['kind']),
            amount: Money.fromJson(r['amount']),
          ),
      ],
      byHour: [for (final r in rows(json['by_hour'])) (hour: i(r['hour']), count: i(r['count']), net: Money.fromJson(r['net']))],
    );
  }
}
