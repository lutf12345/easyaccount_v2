import 'package:decimal/decimal.dart';

/// An amount in Malaysian Ringgit, backed by [Decimal] so it never suffers
/// floating-point error. Amounts travel to and from the server as strings.
///
/// Rounding happens only where [rounded] or [cashRounded] is called, at the
/// points defined in docs/PLAN.md section 7, never implicitly.
class Money implements Comparable<Money> {
  const Money._(this.value);

  factory Money(Decimal value) => Money._(value);

  /// Parses a string such as `"12.50"`. Throws [FormatException] if invalid.
  factory Money.parse(String source) => Money._(Decimal.parse(source.trim()));

  /// Returns null instead of throwing, for form validation.
  static Money? tryParse(String source) {
    final d = Decimal.tryParse(source.trim().replaceAll(',', ''));
    return d == null ? null : Money._(d);
  }

  static final Money zero = Money._(Decimal.zero);

  final Decimal value;

  Money operator +(Money other) => Money._(value + other.value);
  Money operator -(Money other) => Money._(value - other.value);
  Money operator -() => Money._(-value);

  /// Multiplies by a quantity (e.g. unit price × qty). Not rounded.
  Money times(Decimal factor) => Money._(value * factor);

  bool get isZero => value == Decimal.zero;
  bool get isNegative => value < Decimal.zero;

  /// Rounds half away from zero to 2 decimal places (sen).
  Money rounded() => Money._(value.round(scale: 2));

  /// Malaysian cash rounding to the nearest 5 sen:
  /// 1–2 sen round down, 3–4 sen round up to 5, 6–7 sen round down to 5,
  /// 8–9 sen round up. Applies to cash payments only.
  Money cashRounded() {
    final twenty = Decimal.fromInt(20);
    final steps = (rounded().value * twenty).round();
    return Money._((steps / twenty).toDecimal(scaleOnInfinitePrecision: 2));
  }

  /// Plain string for the API, e.g. `"1234.50"`.
  String toApi() => rounded().value.toStringAsFixed(2);

  /// Display string, e.g. `RM 1,234.50` or `-RM 12.00`.
  String format({bool symbol = true}) {
    final fixed = rounded().value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final whole = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
      buf.write(whole[i]);
    }
    final body = '$buf.${parts[1]}';
    final sign = isNegative && !rounded().isZero ? '-' : '';
    return symbol ? '${sign}RM $body' : '$sign$body';
  }

  @override
  int compareTo(Money other) => value.compareTo(other.value);

  bool operator <(Money other) => value < other.value;
  bool operator >(Money other) => value > other.value;
  bool operator <=(Money other) => value <= other.value;
  bool operator >=(Money other) => value >= other.value;

  @override
  bool operator ==(Object other) => other is Money && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => format();
}

/// Percentage `numerator / denominator × 100`, or null when the denominator
/// is zero (shown as "—" in the UI). Used for food cost % and profit margin.
Decimal? safePercent(Money numerator, Money denominator, {int scale = 2}) {
  if (denominator.isZero) return null;
  return ((numerator.value * Decimal.fromInt(100)) / denominator.value)
      .toDecimal(scaleOnInfinitePrecision: 10)
      .round(scale: scale);
}
