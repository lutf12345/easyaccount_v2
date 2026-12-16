/// Calendar-date helpers. Accounting dates have no time or time zone.
abstract final class Dates {
  /// Midnight of [d] (drops the time).
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime today() => dateOnly(DateTime.now());

  /// `yyyy-MM-dd`, the format of a Postgres `date`.
  static String toJson(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// First day of the fiscal year containing [d], for a year starting in
  /// [startMonth] (1 = January). Mirrors `fiscal_year_for()` in SQL.
  static DateTime fiscalYearStart(DateTime d, int startMonth) {
    final year = d.month < startMonth ? d.year - 1 : d.year;
    return DateTime(year, startMonth);
  }
}
