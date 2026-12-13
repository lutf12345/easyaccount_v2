import 'package:decimal/decimal.dart';
import 'package:rational/rational.dart';

import '../../../core/money/money.dart';

/// How the customer paid, and which ledger account receives the money.
enum PaymentMethod {
  cash('Cash', '1000'),
  duitnowQr('DuitNow QR', '1120'),
  card('Card', '1110'),
  onlineTransfer('Online Transfer', '1100'),
  other('Other', '1100');

  const PaymentMethod(this.label, this.accountCode);

  final String label;
  final String accountCode;
}

class SaleCalculationError implements Exception {
  const SaleCalculationError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One product in the cart.
class CartLine {
  const CartLine({
    required this.productId,
    required this.productName,
    required this.revenueAccountCode,
    required this.unitPrice,
    required this.quantity,
  });

  final String productId;
  final String productName;

  /// Revenue account of the product's category (4000, 4100 or 4200).
  final String revenueAccountCode;
  final Money unitPrice;
  final int quantity;
}

enum DiscountType { none, fixed, percent }

class OrderDiscount {
  const OrderDiscount._(this.type, this.amount, this.percent);

  static const none = OrderDiscount._(DiscountType.none, null, null);

  factory OrderDiscount.fixed(Money amount) =>
      OrderDiscount._(DiscountType.fixed, amount, null);

  factory OrderDiscount.percent(Decimal percent) =>
      OrderDiscount._(DiscountType.percent, null, percent);

  final DiscountType type;
  final Money? amount;
  final Decimal? percent;
}

/// SST settings for the business. Off unless the owner turns it on.
class TaxSettings {
  const TaxSettings({
    required this.enabled,
    required this.ratePercent,
    required this.pricesIncludeTax,
  });

  static const off =
      TaxSettings(enabled: false, ratePercent: 0, pricesIncludeTax: false);

  final bool enabled;
  final num ratePercent;
  final bool pricesIncludeTax;

  Decimal get rate => Decimal.parse(ratePercent.toString());

  bool get isExclusive => enabled && !pricesIncludeTax;

  @override
  String toString() => enabled
      ? 'SST $ratePercent% ${pricesIncludeTax ? 'inclusive' : 'exclusive'}'
      : 'no tax';
}

class LineTotals {
  const LineTotals({
    required this.line,
    required this.gross,
    required this.discount,
    required this.tax,
    required this.revenue,
    required this.total,
  });

  final CartLine line;

  /// Unit price × quantity.
  final Money gross;

  /// This line's share of the order discount.
  final Money discount;

  /// This line's share of the SST.
  final Money tax;

  /// Amount credited to the revenue account (gross, less tax when prices
  /// include tax).
  final Money revenue;

  /// What the customer pays for this line before cash rounding.
  final Money total;
}

class SaleTotals {
  const SaleTotals({
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.totalBeforeRounding,
    required this.roundingAdjustment,
    required this.total,
  });

  final List<LineTotals> lines;
  final Money subtotal;
  final Money discount;
  final Money tax;
  final Money totalBeforeRounding;

  /// total − totalBeforeRounding; non-zero only for cash.
  final Money roundingAdjustment;
  final Money total;
}

/// Splits [amount] across [weights] in whole sen so the parts add up
/// exactly, giving leftover sen to the largest remainders (earlier lines
/// win ties). All-zero weights split evenly.
List<Money> allocate(Money amount, List<Money> weights) {
  if (amount.isNegative) {
    throw ArgumentError.value(amount, 'amount', 'must not be negative');
  }
  if (weights.any((w) => w.isNegative)) {
    throw ArgumentError.value(weights, 'weights', 'must not be negative');
  }
  if (weights.isEmpty) {
    if (amount.isZero) return const [];
    throw ArgumentError.value(weights, 'weights', 'must not be empty');
  }

  final sen = (amount.rounded().value * Decimal.fromInt(100)).toBigInt();
  var w = [for (final m in weights) m.value];
  var total = w.fold(Decimal.zero, (a, b) => a + b);
  if (total == Decimal.zero) {
    w = List.filled(w.length, Decimal.one);
    total = Decimal.fromInt(w.length);
  }

  final shares = <BigInt>[];
  final remainders = <Rational>[];
  for (final weight in w) {
    final exact = (Decimal.fromBigInt(sen) * weight) / total;
    final whole = exact.truncate(); // weights and amount are non-negative
    shares.add(whole);
    remainders.add(exact - Rational(whole));
  }

  var left = sen - shares.fold(BigInt.zero, (a, b) => a + b);
  final order = List.generate(w.length, (i) => i)
    ..sort((a, b) {
      final byRemainder = remainders[b].compareTo(remainders[a]);
      return byRemainder != 0 ? byRemainder : a.compareTo(b);
    });
  for (var k = 0; left > BigInt.zero; k++, left -= BigInt.one) {
    shares[order[k % order.length]] += BigInt.one;
  }

  final hundred = Decimal.fromInt(100);
  return [
    for (final s in shares)
      Money((Decimal.fromBigInt(s) / hundred).toDecimal()),
  ];
}

/// Calculates a sale (docs/superpowers/specs/2026-12-13-phase-2-design.md).
SaleTotals calculateSale(
  List<CartLine> lines, {
  OrderDiscount discount = OrderDiscount.none,
  TaxSettings tax = TaxSettings.off,
  required PaymentMethod method,
}) {
  if (lines.isEmpty) throw const SaleCalculationError('The cart is empty.');
  for (final l in lines) {
    if (l.quantity <= 0) {
      throw SaleCalculationError('Quantity for ${l.productName} must be at least 1.');
    }
    if (l.unitPrice.isNegative || l.unitPrice.rounded() != l.unitPrice) {
      throw SaleCalculationError('Price for ${l.productName} is not valid.');
    }
  }

  final grosses = [for (final l in lines) l.unitPrice.times(Decimal.fromInt(l.quantity))];
  final subtotal = grosses.fold(Money.zero, (a, b) => a + b);

  var discountTotal = switch (discount.type) {
    DiscountType.none => Money.zero,
    DiscountType.fixed => discount.amount!,
    DiscountType.percent => _percentOf(subtotal, discount.percent!),
  };
  if (discountTotal.isNegative) {
    throw const SaleCalculationError('A discount cannot be negative.');
  }
  if (discountTotal.rounded() != discountTotal) {
    throw const SaleCalculationError('A discount must be in whole sen.');
  }
  if (discountTotal > subtotal) discountTotal = subtotal;

  final lineDiscounts = allocate(discountTotal, grosses);
  final nets = [for (var i = 0; i < lines.length; i++) grosses[i] - lineDiscounts[i]];
  final net = subtotal - discountTotal;

  var taxTotal = Money.zero;
  if (tax.enabled && tax.rate > Decimal.zero) {
    final hundred = Decimal.fromInt(100);
    final divisor = tax.pricesIncludeTax ? hundred + tax.rate : hundred;
    taxTotal = Money(((net.value * tax.rate) / divisor)
            .toDecimal(scaleOnInfinitePrecision: 10))
        .rounded();
  }
  final lineTaxes = allocate(taxTotal, nets);

  final totals = <LineTotals>[
    for (var i = 0; i < lines.length; i++)
      LineTotals(
        line: lines[i],
        gross: grosses[i],
        discount: lineDiscounts[i],
        tax: lineTaxes[i],
        revenue: tax.pricesIncludeTax && tax.enabled
            ? grosses[i] - lineTaxes[i]
            : grosses[i],
        total: tax.isExclusive ? nets[i] + lineTaxes[i] : nets[i],
      ),
  ];

  final before = tax.isExclusive ? net + taxTotal : net;
  final payable = method == PaymentMethod.cash ? before.cashRounded() : before;
  return SaleTotals(
    lines: totals,
    subtotal: subtotal,
    discount: discountTotal,
    tax: taxTotal,
    totalBeforeRounding: before,
    roundingAdjustment: payable - before,
    total: payable,
  );
}

Money _percentOf(Money amount, Decimal percent) {
  if (percent < Decimal.zero || percent > Decimal.fromInt(100)) {
    throw const SaleCalculationError('A percentage discount must be 0–100%.');
  }
  return Money(((amount.value * percent) / Decimal.fromInt(100))
          .toDecimal(scaleOnInfinitePrecision: 10))
      .rounded();
}
