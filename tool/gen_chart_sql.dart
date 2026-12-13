// Prints the SQL VALUES rows for the default chart of accounts, for pasting
// into the seed_default_accounts() migration.
//
//   fvm dart run tool/gen_chart_sql.dart
//
// test/features/accounting/chart_sql_sync_test.dart fails if the migration
// and lib/features/accounting/domain/default_chart.dart disagree.
import 'package:eazy_accounting/features/accounting/domain/default_chart.dart';

void main() {
  final rows = <String>[];
  for (final t in defaultChartOfAccounts) {
    final name = t.name.replaceAll("'", "''");
    rows.add("    ('${t.code}', '$name', '${t.type.name}', "
        "'${t.subtype.dbName}', '${t.normal.name}', '${t.cashFlow.name}', "
        '${t.system})');
  }
  // ignore: avoid_print
  print(rows.join(',\n'));
}
