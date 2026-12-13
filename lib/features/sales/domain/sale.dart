import '../../../core/money/money.dart';
import 'sale_calculator.dart';

enum SaleStatus {
  completed('Completed'),
  voided('Voided'),
  partiallyRefunded('Partly refunded'),
  refunded('Refunded');

  const SaleStatus(this.label);

  final String label;
}

/// One line of a completed sale. Name, price and amounts are snapshots, so
/// later menu changes never alter history.
class SaleLine {
  SaleLine({
    required this.lineNo,
    required this.productId,
    required this.productName,
    required this.revenueAccountCode,
    required this.quantity,
    required this.unitPrice,
    required this.gross,
    required this.discount,
    required this.tax,
    required this.revenue,
    required this.total,
    this.cost,
    this.recipeVersion,
    this.restockOnRefund = false,
    this.refundedQuantity = 0,
    Money? refundedTotal,
    Money? refundedTax,
  })  : refundedTotal = refundedTotal ?? Money.zero,
        refundedTax = refundedTax ?? Money.zero;

  final int lineNo;
  final String productId;
  final String productName;
  final String revenueAccountCode;
  final int quantity;
  final Money unitPrice;
  final Money gross;
  final Money discount;
  final Money tax;
  final Money revenue;

  /// What the customer paid for this line before cash rounding.
  final Money total;

  /// Ingredient cost of the whole line at the time of sale (null when the
  /// product had no recipe).
  final Money? cost;
  final int? recipeVersion;

  /// Whether a refund of this line puts its ingredients back, from the
  /// category at the time of sale.
  final bool restockOnRefund;
  final int refundedQuantity;
  final Money refundedTotal;
  final Money refundedTax;

  int get remainingQuantity => quantity - refundedQuantity;

  SaleLine withRefund(int qty, Money total, Money tax) => SaleLine(
        lineNo: lineNo,
        productId: productId,
        productName: productName,
        revenueAccountCode: revenueAccountCode,
        quantity: quantity,
        unitPrice: unitPrice,
        gross: gross,
        discount: discount,
        tax: this.tax,
        revenue: revenue,
        total: this.total,
        cost: cost,
        recipeVersion: recipeVersion,
        restockOnRefund: restockOnRefund,
        refundedQuantity: refundedQuantity + qty,
        refundedTotal: refundedTotal + total,
        refundedTax: refundedTax + tax,
      );
}

class Sale {
  const Sale({
    required this.id,
    required this.saleNo,
    required this.businessDate,
    required this.createdAt,
    required this.cashierId,
    required this.cashierName,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.pricesIncludeTax,
    required this.roundingAdjustment,
    required this.total,
    required this.paymentMethod,
    required this.tendered,
    required this.change,
    required this.status,
    required this.journalEntryId,
    this.voidedBy,
    this.voidReason,
    this.voidJournalEntryId,
    this.amountRefunded,
    this.stockShortages = const [],
  });

  final String id;
  final String saleNo;
  final DateTime businessDate;
  final DateTime createdAt;
  final String cashierId;
  final String cashierName;
  final List<SaleLine> lines;
  final Money subtotal;
  final Money discount;
  final Money tax;
  final bool pricesIncludeTax;
  final Money roundingAdjustment;

  /// Amount paid by the customer.
  final Money total;
  final PaymentMethod paymentMethod;
  final Money tendered;
  final Money change;
  final SaleStatus status;
  final String journalEntryId;
  final String? voidedBy;
  final String? voidReason;
  final String? voidJournalEntryId;

  /// Total paid back in refunds so far.
  final Money? amountRefunded;

  /// Ingredients this sale took below zero (stock was allowed to go
  /// negative; the count is probably off).
  final List<String> stockShortages;

  int get itemCount => lines.fold(0, (s, l) => s + l.quantity);

  Sale copyWith({
    List<SaleLine>? lines,
    SaleStatus? status,
    String? voidedBy,
    String? voidReason,
    String? voidJournalEntryId,
    Money? amountRefunded,
  }) =>
      Sale(
        id: id,
        saleNo: saleNo,
        businessDate: businessDate,
        createdAt: createdAt,
        cashierId: cashierId,
        cashierName: cashierName,
        lines: lines ?? this.lines,
        subtotal: subtotal,
        discount: discount,
        tax: tax,
        pricesIncludeTax: pricesIncludeTax,
        roundingAdjustment: roundingAdjustment,
        total: total,
        paymentMethod: paymentMethod,
        tendered: tendered,
        change: change,
        status: status ?? this.status,
        journalEntryId: journalEntryId,
        voidedBy: voidedBy ?? this.voidedBy,
        voidReason: voidReason ?? this.voidReason,
        voidJournalEntryId: voidJournalEntryId ?? this.voidJournalEntryId,
        amountRefunded: amountRefunded ?? this.amountRefunded,
        stockShortages: stockShortages,
      );
}

class RefundLine {
  const RefundLine({
    required this.saleLineNo,
    required this.quantity,
    required this.total,
    required this.tax,
  });

  final int saleLineNo;
  final int quantity;

  /// Line amount refunded, before cash rounding.
  final Money total;
  final Money tax;
}

class Refund {
  Refund({
    required this.id,
    required this.refundNo,
    required this.saleId,
    required this.createdAt,
    required this.createdBy,
    required this.approvedBy,
    required this.reason,
    required this.lines,
    required this.amountBeforeRounding,
    required this.amountPaid,
    required this.journalEntryId,
    Money? restockedCost,
  }) : restockedCost = restockedCost ?? Money.zero;

  final String id;
  final String refundNo;
  final String saleId;
  final DateTime createdAt;
  final String createdBy;
  final String approvedBy;
  final String reason;
  final List<RefundLine> lines;
  final Money amountBeforeRounding;
  final Money amountPaid;
  final String journalEntryId;

  /// Ingredient cost put back into stock (sealed items only).
  final Money restockedCost;
}

/// What the POS sends: product and quantity only. Prices are looked up.
class SaleItemRequest {
  const SaleItemRequest(this.productId, this.quantity);

  final String productId;
  final int quantity;
}

enum SaleErrorCode {
  invalid,
  notFound,
  notAuthorised,
  productUnavailable,
  insufficientPayment,
  voidNotAllowed,
  refundExceedsSale,

  /// The total differs from what the cashier was shown.
  totalChanged,
}

class SaleException implements Exception {
  const SaleException(this.code, this.message);

  final SaleErrorCode code;
  final String message;

  @override
  String toString() => message;
}

/// What a refund would pay back, worked out before it is confirmed.
class RefundQuote {
  const RefundQuote({
    required this.quantities,
    required this.lines,
    required this.amountBeforeRounding,
    required this.tax,
    required this.amountPaid,
  });

  /// Sale line number → quantity (zeros removed).
  final Map<int, int> quantities;
  final List<RefundLine> lines;
  final Money amountBeforeRounding;
  final Money tax;

  /// Paid back to the customer, after cash rounding.
  final Money amountPaid;
}
