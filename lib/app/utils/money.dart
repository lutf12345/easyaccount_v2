import 'package:intl/intl.dart';

/// Money is held as an `int` number of sen (cents), never as `double`, so
/// sums are exact. Postgres stores it as `numeric(18, 2)`.
abstract final class Money {
  /// Largest amount accepted from input: 999,999,999,999.99.
  static const int maxCents = 99999999999999;

  static final RegExp _input = RegExp(r'^\d*(\.\d{0,2})?$');

  /// Parses user input such as `1,234.5` → 123450. Returns null for
  /// anything that isn't a non-negative amount with at most 2 decimals.
  static int? parse(String input) {
    final text = input.replaceAll(',', '').replaceAll(' ', '').trim();
    if (text.isEmpty || text == '.' || !_input.hasMatch(text)) return null;
    final parts = text.split('.');
    final whole = parts[0].isEmpty ? 0 : int.tryParse(parts[0]);
    if (whole == null) return null;
    final frac = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    final cents = whole * 100 + int.parse(frac);
    return cents > maxCents ? null : cents;
  }

  /// Reads a `numeric` column. PostgREST sends a JSON number (or a string
  /// for very large values).
  static int fromJson(Object? value) => switch (value) {
        int n => n * 100,
        num n => (n * 100).round(),
        String s => parseSigned(s) ?? 0,
        _ => 0,
      };

  /// Like [parse] but allows a leading minus (for values from the server).
  static int? parseSigned(String s) {
    final t = s.trim();
    if (t.startsWith('-')) {
      final v = parse(t.substring(1));
      return v == null ? null : -v;
    }
    return parse(t);
  }

  /// Exact decimal string for the database, e.g. 123450 → `1234.50`.
  static String toJson(int cents) {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  /// Grouped with 2 decimals for [locale], without a currency symbol,
  /// e.g. `1,234.50` (journal columns are already labelled Debit/Credit).
  static String format(int cents, String locale) =>
      NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 2).format(cents / 100);

  /// Plain value for an input field: `1234.50`, or empty for zero.
  static String toInput(int cents) => cents == 0 ? '' : toJson(cents);
}
