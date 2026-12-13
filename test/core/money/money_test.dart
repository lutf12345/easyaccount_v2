import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String s) => Money.parse(s);

void main() {
  group('Money arithmetic', () {
    test('adds without floating-point error', () {
      // 0.1 + 0.2 is 0.30000000000000004 with doubles.
      expect(rm('0.10') + rm('0.20'), rm('0.30'));
    });

    test('unit price × quantity', () {
      expect(rm('12.90').times(Decimal.fromInt(3)), rm('38.70'));
    });

    test('rounds half away from zero to 2 dp', () {
      expect(rm('1.005').rounded(), rm('1.01'));
      expect(rm('1.004').rounded(), rm('1.00'));
      expect(rm('-1.005').rounded(), rm('-1.01'));
    });
  });

  group('Malaysian 5 sen cash rounding', () {
    final cases = {
      '10.00': '10.00',
      '10.01': '10.00',
      '10.02': '10.00',
      '10.03': '10.05',
      '10.04': '10.05',
      '10.05': '10.05',
      '10.06': '10.05',
      '10.07': '10.05',
      '10.08': '10.10',
      '10.09': '10.10',
    };
    cases.forEach((input, expected) {
      test('$input -> $expected', () {
        expect(rm(input).cashRounded(), rm(expected));
      });
    });
  });

  group('format', () {
    test('thousands separators and RM symbol', () {
      expect(rm('1234567.5').format(), 'RM 1,234,567.50');
      expect(rm('0').format(), 'RM 0.00');
      expect(rm('999').format(), 'RM 999.00');
    });

    test('negative amounts', () {
      expect(rm('-12').format(), '-RM 12.00');
    });

    test('API string', () {
      expect(rm('5').toApi(), '5.00');
    });
  });

  group('tryParse', () {
    test('accepts commas and spaces', () {
      expect(Money.tryParse(' 1,200.50 '), rm('1200.50'));
    });

    test('returns null for invalid input', () {
      expect(Money.tryParse('abc'), isNull);
      expect(Money.tryParse(''), isNull);
    });
  });

  group('safePercent', () {
    test('food cost percentage', () {
      expect(safePercent(rm('350'), rm('1000')), Decimal.parse('35'));
    });

    test('rounds to 2 dp', () {
      expect(safePercent(rm('1'), rm('3')), Decimal.parse('33.33'));
    });

    test('zero denominator returns null', () {
      expect(safePercent(rm('10'), Money.zero), isNull);
    });
  });
}
