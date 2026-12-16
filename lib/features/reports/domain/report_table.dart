import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';

import '../../../core/money/money.dart';

/// A column of a report. Numeric columns are right-aligned.
class ReportColumn {
  const ReportColumn(this.label, {this.numeric = false});

  final String label;
  final bool numeric;
}

enum ReportRowStyle { normal, heading, total }

/// One row. Cells are [Money], [Decimal], [int], [DateTime], [String] or
/// null (shown as "—").
class ReportRow {
  const ReportRow(this.cells, {this.style = ReportRowStyle.normal});

  final List<Object?> cells;
  final ReportRowStyle style;
}

/// A finished report. The screen, the CSV and the PDF all render this same
/// object, so their figures cannot differ.
class ReportTable {
  ReportTable({
    required this.title,
    required this.period,
    required this.columns,
    required this.rows,
    this.notes = const [],
  }) : assert(rows.every((r) => r.cells.length == columns.length));

  final String title;

  /// "1 Dec 2026 to 13 Dec 2026" or "As at 13 Dec 2026".
  final String period;
  final List<ReportColumn> columns;
  final List<ReportRow> rows;
  final List<String> notes;

  bool get isEmpty => rows.every((r) => r.style != ReportRowStyle.normal);

  /// The last total row's cell in the column called [label].
  Object? totalOf(String label) => rows
      .lastWhere((r) => r.style == ReportRowStyle.total)
      .cells[columns.indexWhere((c) => c.label == label)];
}

final reportDate = DateFormat('d MMM yyyy');

/// How a cell reads on screen and in the PDF. Headings and totals leave
/// empty cells blank instead of showing a dash.
String formatCell(Object? cell, {ReportRowStyle style = ReportRowStyle.normal}) => switch (cell) {
      null => style == ReportRowStyle.normal ? '—' : '',
      Money m => m.format(symbol: false),
      DateTime d => reportDate.format(d),
      _ => '$cell',
    };
