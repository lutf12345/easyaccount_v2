import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';

/// How much of an ingredient is on hand and what it cost, kept as a
/// weighted average (docs/superpowers/specs/2026-12-13-phase-3-design.md).
///
/// [value] is always whole sen and every movement's cost is whole sen, so
/// the sum of values always equals the Inventory accounts in the ledger.
class StockLevel {
  const StockLevel({
    required this.quantity,
    required this.value,
    required this.lastAverage,
  });

  static final empty =
      StockLevel(quantity: Decimal.zero, value: Money.zero, lastAverage: Decimal.zero);

  /// In the ingredient's base unit (g, ml or pcs). May be negative when
  /// sales used more than the system knew was there.
  final Decimal quantity;
  final Money value;

  /// Average cost per base unit the last time stock was positive. Used to
  /// cost stock taken out while the quantity is zero or negative.
  final Decimal lastAverage;

  /// Cost per base unit now (6 decimal places).
  Decimal get averageCost => quantity > Decimal.zero ? _average(value, quantity) : lastAverage;

  /// Adds [qty] that cost [cost] in total. See [receive].
  StockLevel putIn(Decimal qty, Money cost) => receive(qty, cost).$1;

  /// Adds [qty] that cost [cost] in total, and returns the cost variance.
  ///
  /// When stock was below zero, the units sold short were costed at the
  /// last average. They are settled at the incoming unit cost: what is left
  /// on hand is valued at that cost, and the difference (positive: they
  /// cost more than recorded) belongs in cost of goods sold. So value never
  /// has the opposite sign to quantity, and zero stock has no value.
  (StockLevel, Money) receive(Decimal qty, Money cost) {
    if (qty <= Decimal.zero) throw ArgumentError.value(qty, 'qty', 'must be positive');
    if (cost.isNegative || cost.rounded() != cost) {
      throw ArgumentError.value(cost, 'cost', 'must be zero or more, in whole sen');
    }
    final q = quantity + qty;
    if (quantity >= Decimal.zero) return (_next(q, value + cost), Money.zero);
    final v = q == Decimal.zero
        ? Money.zero
        : Money(((q * cost.value) / qty).toDecimal(scaleOnInfinitePrecision: 10)).rounded();
    return (_next(q, v), value + cost - v);
  }

  /// Takes [qty] out; returns the new level and the cost of what was taken.
  (StockLevel, Money) takeOut(Decimal qty) {
    if (qty <= Decimal.zero) throw ArgumentError.value(qty, 'qty', 'must be positive');
    final Money cost;
    if (qty == quantity) {
      cost = value;
    } else if (quantity > Decimal.zero) {
      cost = Money(((qty * value.value) / quantity).toDecimal(scaleOnInfinitePrecision: 10))
          .rounded();
    } else {
      cost = Money(qty * lastAverage).rounded();
    }
    return (_next(quantity - qty, value - cost), cost);
  }

  StockLevel _next(Decimal q, Money v) => StockLevel(
        quantity: q,
        value: v,
        lastAverage: q > Decimal.zero ? _average(v, q) : lastAverage,
      );

  /// Truncated to 6 decimals, as `trunc(..., 6)` in the database.
  static Decimal _average(Money v, Decimal q) =>
      (v.value / q).toDecimal(scaleOnInfinitePrecision: 12).truncate(scale: 6);
}
