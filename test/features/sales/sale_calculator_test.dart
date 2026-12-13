import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money.parse(v);
Decimal d(String v) => Decimal.parse(v);

CartLine line(String price, int qty, {String account = '4000', String id = 'p'}) =>
    CartLine(
      productId: id,
      productName: 'Item $id',
      revenueAccountCode: account,
      unitPrice: rm(price),
      quantity: qty,
    );

const sst6 = TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: false);
const sst6Incl = TaxSettings(enabled: true, ratePercent: 6, pricesIncludeTax: true);

void main() {
  group('allocate', () {
    test('splits exactly with largest remainder', () {
      expect(allocate(rm('10.00'), [rm('1'), rm('1'), rm('1')]),
          [rm('3.34'), rm('3.33'), rm('3.33')]);
    });

    test('follows the weights', () {
      expect(allocate(rm('3.00'), [rm('25.80'), rm('5.00')]),
          [rm('2.51'), rm('0.49')]);
    });

    test('sums to the amount for awkward splits', () {
      final parts = allocate(rm('0.07'), [rm('3'), rm('3'), rm('3'), rm('1')]);
      expect(parts.fold(Money.zero, (a, b) => a + b), rm('0.07'));
    });

    test('zero amount gives zeros; all-zero weights split evenly', () {
      expect(allocate(Money.zero, [rm('5'), rm('7')]), [Money.zero, Money.zero]);
      expect(allocate(rm('0.03'), [Money.zero, Money.zero]),
          [rm('0.02'), rm('0.01')]);
    });

    test('rejects a negative amount', () {
      expect(() => allocate(rm('-1'), [rm('1')]), throwsArgumentError);
    });
  });

  group('calculateSale', () {
    test('subtotal is price × quantity summed', () {
      final t = calculateSale([line('12.90', 2), line('6.50', 1, id: 'q')],
          method: PaymentMethod.card);
      expect(t.subtotal, rm('32.30'));
      expect(t.discount, Money.zero);
      expect(t.tax, Money.zero);
      expect(t.total, rm('32.30'));
      expect(t.lines.first.gross, rm('25.80'));
    });

    test('rejects an empty cart and non-positive quantities', () {
      expect(() => calculateSale([], method: PaymentMethod.cash),
          throwsA(isA<SaleCalculationError>()));
      expect(() => calculateSale([line('5.00', 0)], method: PaymentMethod.cash),
          throwsA(isA<SaleCalculationError>()));
    });

    test('fixed discount is allocated across lines', () {
      final t = calculateSale([line('25.80', 1), line('5.00', 1, id: 'q')],
          discount: OrderDiscount.fixed(rm('3.00')), method: PaymentMethod.card);
      expect(t.discount, rm('3.00'));
      expect(t.lines.map((l) => l.discount), [rm('2.51'), rm('0.49')]);
      expect(t.total, rm('27.80'));
    });

    test('percent discount rounds to sen and is capped at subtotal', () {
      final t = calculateSale([line('12.90', 1)],
          discount: OrderDiscount.percent(d('10')), method: PaymentMethod.card);
      expect(t.discount, rm('1.29'));

      final capped = calculateSale([line('12.90', 1)],
          discount: OrderDiscount.fixed(rm('50.00')), method: PaymentMethod.card);
      expect(capped.discount, rm('12.90'));
      expect(capped.total, Money.zero);
    });

    test('rejects negative or over-100% discounts', () {
      expect(
          () => calculateSale([line('5.00', 1)],
              discount: OrderDiscount.fixed(rm('-1')), method: PaymentMethod.cash),
          throwsA(isA<SaleCalculationError>()));
      expect(
          () => calculateSale([line('5.00', 1)],
              discount: OrderDiscount.percent(d('101')), method: PaymentMethod.cash),
          throwsA(isA<SaleCalculationError>()));
    });

    test('exclusive SST is added on the discounted amount', () {
      final t = calculateSale([line('20.00', 1)],
          discount: OrderDiscount.fixed(rm('2.00')), tax: sst6, method: PaymentMethod.card);
      expect(t.tax, rm('1.08')); // 18.00 × 6%
      expect(t.total, rm('19.08'));
      expect(t.lines.single.revenue, rm('20.00'));
    });

    test('inclusive SST is extracted from the price', () {
      final t = calculateSale([line('10.60', 1)], tax: sst6Incl, method: PaymentMethod.card);
      expect(t.tax, rm('0.60')); // 10.60 × 6 / 106
      expect(t.total, rm('10.60'));
      expect(t.lines.single.revenue, rm('10.00'));
    });

    test('cash totals round to 5 sen; card totals do not', () {
      final cash = calculateSale([line('12.92', 1)], method: PaymentMethod.cash);
      expect(cash.totalBeforeRounding, rm('12.92'));
      expect(cash.total, rm('12.90'));
      expect(cash.roundingAdjustment, rm('-0.02'));

      final up = calculateSale([line('12.93', 1)], method: PaymentMethod.cash);
      expect(up.total, rm('12.95'));
      expect(up.roundingAdjustment, rm('0.02'));

      final card = calculateSale([line('12.92', 1)], method: PaymentMethod.card);
      expect(card.total, rm('12.92'));
      expect(card.roundingAdjustment, Money.zero);
    });

    test('line totals always add up to the total before rounding', () {
      final t = calculateSale(
        [line('13.90', 3), line('4.50', 2, id: 'q', account: '4100'), line('2.00', 1, id: 'r')],
        discount: OrderDiscount.percent(d('7')),
        tax: sst6,
        method: PaymentMethod.cash,
      );
      final sum = t.lines.fold(Money.zero, (s, l) => s + l.total);
      expect(sum, t.totalBeforeRounding);
      expect(t.lines.fold(Money.zero, (s, l) => s + l.discount), t.discount);
      expect(t.lines.fold(Money.zero, (s, l) => s + l.tax), t.tax);
    });

    test('revenue + tax − discount equals total before rounding (both tax modes)', () {
      for (final tax in [sst6, sst6Incl, TaxSettings.off]) {
        final t = calculateSale([line('13.90', 3), line('4.50', 2, id: 'q')],
            discount: OrderDiscount.fixed(rm('5.55')), tax: tax, method: PaymentMethod.cash);
        final revenue = t.lines.fold(Money.zero, (s, l) => s + l.revenue);
        expect(revenue + t.tax - t.discount, t.totalBeforeRounding, reason: '$tax');
      }
    });
  });
}
