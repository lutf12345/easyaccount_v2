import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../expenses/domain/expense.dart';

class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    this.contact = '',
    this.phone = '',
    this.email = '',
    this.termsDays = 30,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String contact;
  final String phone;
  final String email;

  /// Days after the invoice date that payment is due.
  final int termsDays;
  final bool isActive;
}

/// A price a supplier charged for an ingredient, per base unit (g, ml or
/// piece). Recorded on every goods receipt.
class SupplierPrice {
  const SupplierPrice({
    required this.supplierId,
    required this.ingredientId,
    required this.unitCost,
    required this.date,
  });

  final String supplierId;
  final String ingredientId;
  final Decimal unitCost;
  final DateTime date;
}

class PurchaseOrderLine {
  PurchaseOrderLine({
    required this.lineNo,
    required this.ingredientId,
    required this.quantity,
    required this.total,
    Decimal? received,
    Money? receivedCost,
  })  : received = received ?? Decimal.zero,
        receivedCost = receivedCost ?? Money.zero;

  final int lineNo;
  final String ingredientId;

  /// Ordered, in base units.
  final Decimal quantity;

  /// Agreed price for the whole line.
  final Money total;
  final Decimal received;
  final Money receivedCost;

  Decimal get outstanding => quantity - received;

  /// Cost of receiving [qty] more: the line's price share, and whatever is
  /// left of the price when the line is completed, so it adds up exactly.
  Money costOf(Decimal qty) => received + qty >= quantity
      ? total - receivedCost
      : Money(((total.value * qty) / quantity).toDecimal(scaleOnInfinitePrecision: 10)).rounded();

  PurchaseOrderLine receive(Decimal qty, Money cost) => PurchaseOrderLine(
        lineNo: lineNo,
        ingredientId: ingredientId,
        quantity: quantity,
        total: total,
        received: received + qty,
        receivedCost: receivedCost + cost,
      );
}

enum PurchaseOrderStatus {
  ordered('Ordered'),
  partlyReceived('Partly received'),
  received('Received'),
  cancelled('Cancelled');

  const PurchaseOrderStatus(this.label);
  final String label;
}

class PurchaseOrder {
  PurchaseOrder({
    required this.id,
    required this.poNo,
    required this.supplierId,
    required this.date,
    required this.lines,
    this.cancelled = false,
    Money? invoiced,
  }) : invoiced = invoiced ?? Money.zero;

  final String id;
  final int poNo;
  final String supplierId;
  final DateTime date;
  final List<PurchaseOrderLine> lines;
  final bool cancelled;

  /// Received value already matched to supplier invoices.
  final Money invoiced;

  Money get total => lines.fold(Money.zero, (s, l) => s + l.total);
  Money get receivedValue => lines.fold(Money.zero, (s, l) => s + l.receivedCost);

  /// Goods received that no invoice has covered yet (owed, in Accounts
  /// Payable, from the receipt).
  Money get uninvoiced => receivedValue - invoiced;

  PurchaseOrderStatus get status {
    if (cancelled) return PurchaseOrderStatus.cancelled;
    if (lines.every((l) => l.outstanding <= Decimal.zero)) return PurchaseOrderStatus.received;
    if (lines.any((l) => l.received > Decimal.zero)) return PurchaseOrderStatus.partlyReceived;
    return PurchaseOrderStatus.ordered;
  }

  PurchaseOrder copyWith({List<PurchaseOrderLine>? lines, bool? cancelled, Money? invoiced}) => PurchaseOrder(
        id: id,
        poNo: poNo,
        supplierId: supplierId,
        date: date,
        lines: lines ?? this.lines,
        cancelled: cancelled ?? this.cancelled,
        invoiced: invoiced ?? this.invoiced,
      );
}

class GoodsReceipt {
  const GoodsReceipt({
    required this.id,
    required this.grNo,
    required this.purchaseOrderId,
    required this.date,
    required this.lines,
  });

  final String id;
  final int grNo;
  final String purchaseOrderId;
  final DateTime date;
  final List<({int lineNo, Decimal quantity, Money cost})> lines;

  Money get total => lines.fold(Money.zero, (s, l) => s + l.cost);
}

class SupplierPayment {
  const SupplierPayment({
    required this.id,
    required this.date,
    required this.amount,
    required this.paidFrom,
    required this.journalEntryId,
  });

  final String id;
  final DateTime date;
  final Money amount;
  final ExpensePaidFrom paidFrom;
  final String journalEntryId;
}

class SupplierInvoice {
  SupplierInvoice({
    required this.id,
    required this.supplierId,
    required this.reference,
    required this.date,
    required this.dueDate,
    required this.amount,
    required this.purchaseOrderId,
    Money? variance,
    this.payments = const [],
  }) : variance = variance ?? Money.zero;

  final String id;
  final String supplierId;

  /// The supplier's own invoice number.
  final String reference;
  final DateTime date;
  final DateTime dueDate;
  final Money amount;
  final String purchaseOrderId;

  /// Invoice amount minus the received value it covers, posted to cost of
  /// goods sold.
  final Money variance;
  final List<SupplierPayment> payments;

  Money get paid => payments.fold(Money.zero, (s, p) => s + p.amount);
  Money get outstanding => amount - paid;
  bool get isPaid => outstanding.isZero;

  SupplierInvoice withPayment(SupplierPayment p) => SupplierInvoice(
        id: id,
        supplierId: supplierId,
        reference: reference,
        date: date,
        dueDate: dueDate,
        amount: amount,
        purchaseOrderId: purchaseOrderId,
        variance: variance,
        payments: [...payments, p],
      );
}

/// Unpaid amounts by age of the invoice (plan section 8).
class AgeingRow {
  AgeingRow(this.supplier);

  final Supplier supplier;
  var days0to30 = Money.zero;
  var days31to60 = Money.zero;
  var over60 = Money.zero;

  Money get total => days0to30 + days31to60 + over60;
}

enum PurchasingErrorCode { notAuthorised, invalid, notFound }

class PurchasingException implements Exception {
  const PurchasingException(this.code, this.message);

  final PurchasingErrorCode code;
  final String message;

  @override
  String toString() => 'PurchasingException(${code.name}): $message';
}
