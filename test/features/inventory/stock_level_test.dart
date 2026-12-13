import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/inventory/domain/stock.dart';
import 'package:flutter_test/flutter_test.dart';

Decimal q(String v) => Decimal.parse(v);
Money rm(String v) => Money.parse(v);

void main() {
  test('stock in adds quantity and value; average is value ÷ quantity', () {
    final s = StockLevel.empty.putIn(q('1000'), rm('12.00')).putIn(q('500'), rm('9.00'));
    expect(s.quantity, q('1500'));
    expect(s.value, rm('21.00'));
    expect(s.averageCost, q('0.014'));
  });

  test('taking part of the stock costs the rounded share', () {
    final s = StockLevel.empty.putIn(q('3'), rm('10.00'));
    final (after, cost) = s.takeOut(q('1'));
    expect(cost, rm('3.33'));
    expect(after.value, rm('6.67'));
    expect(after.quantity, q('2'));
  });

  test('taking the last of the stock takes exactly the remaining value', () {
    var s = StockLevel.empty.putIn(q('3'), rm('10.00'));
    Money total = Money.zero;
    for (var i = 0; i < 3; i++) {
      final (next, cost) = s.takeOut(q('1'));
      s = next;
      total += cost;
    }
    expect(total, rm('10.00'));
    expect(s.value, Money.zero);
    expect(s.quantity, Decimal.zero);
  });

  test('taking from empty stock costs the last average and goes negative', () {
    var s = StockLevel.empty.putIn(q('10'), rm('5.00'));
    (s, _) = s.takeOut(q('10'));
    final (after, cost) = s.takeOut(q('2'));
    expect(cost, rm('1.00')); // last average 0.50
    expect(after.quantity, q('-2'));
    expect(after.value, rm('-1.00'));
  });

  test('stock never seen before costs nothing to take out', () {
    final (after, cost) = StockLevel.empty.takeOut(q('5'));
    expect(cost, Money.zero);
    expect(after.quantity, q('-5'));
  });

  test('restocking after going negative brings the average back', () {
    var s = StockLevel.empty.putIn(q('10'), rm('5.00'));
    (s, _) = s.takeOut(q('12')); // -2 at 0.50 → value -1.00
    s = s.putIn(q('10'), rm('6.00'));
    expect(s.quantity, q('8'));
    expect(s.value, rm('4.80'), reason: 'the 8 left are valued at the new cost, 0.60');
    expect(s.averageCost, q('0.6'));
  });

  test('quantities must be positive and costs non-negative', () {
    expect(() => StockLevel.empty.putIn(q('0'), rm('1.00')), throwsArgumentError);
    expect(() => StockLevel.empty.putIn(q('1'), rm('-1.00')), throwsArgumentError);
    expect(() => StockLevel.empty.takeOut(q('-1')), throwsArgumentError);
  });

  group('review fixes', () {
    test('stock in after a shortfall settles it at the incoming cost', () {
      var s = StockLevel.empty.putIn(q('10'), rm('10.00'));
      (s, _) = s.takeOut(q('20')); // -10 at the last average 1.00
      expect(s.value, rm('-10.00'));
      final (after, variance) = s.receive(q('12'), rm('9.60'));
      expect(after.quantity, q('2'));
      expect(after.value, rm('1.60'), reason: 'the 2 left are worth what they cost: 0.80 each');
      expect(variance, rm('-2.00'), reason: 'the 10 sold short cost 0.80, not 1.00');
      expect(after.averageCost, q('0.8'));
    });

    test('stock that ends at exactly zero after a shortfall has no value left', () {
      var s = StockLevel.empty.putIn(q('10'), rm('10.00'));
      (s, _) = s.takeOut(q('20'));
      final (after, variance) = s.receive(q('10'), rm('5.00'));
      expect(after.quantity, Decimal.zero);
      expect(after.value, Money.zero);
      expect(variance, rm('-5.00'));
    });

    test('average cost is truncated to 6 decimals, as in the database', () {
      final s = StockLevel.empty.putIn(q('1024'), rm('1.00'));
      expect(s.averageCost, q('0.000976'));
    });
  });
}
