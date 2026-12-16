import 'dart:io';

import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/features/accounting/domain/default_chart.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app and the database must agree on account codes and permission
/// codes. These tests read the SQL migrations directly.
void main() {
  String readMigration(String suffix) {
    final file = Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .firstWhere((f) => f.path.endsWith(suffix));
    return file.readAsStringSync();
  }

  test('SQL default chart matches default_chart.dart', () {
    final sql = readMigration('_business_onboarding.sql');
    final start = sql.indexOf('BEGIN GENERATED CHART');
    final end = sql.indexOf('END GENERATED CHART');
    expect(start, greaterThan(0));
    final block = sql.substring(start, end);

    final row = RegExp(
        r"\('(\d{4})', '((?:[^']|'')*)', '(\w+)', '(\w+)', '(\w+)', '(\w+)', (true|false)\)");
    final rows = row.allMatches(block).map((m) => [
          for (var i = 1; i <= 7; i++) m.group(i)!.replaceAll("''", "'"),
        ]);
    final expected = defaultChartOfAccounts.map((t) => [
          t.code,
          t.name,
          t.type.name,
          t.subtype.dbName,
          t.normal.name,
          t.cashFlow.name,
          '${t.system}',
        ]);

    expect(rows.toList(), expected.toList(),
        reason: 'Run `fvm dart run tool/gen_chart_sql.dart` and paste the '
            'output into the migration.');
  });

  test('account codes are unique and four digits', () {
    final codes = defaultChartOfAccounts.map((t) => t.code).toList();
    expect(codes.toSet().length, codes.length);
    expect(codes.every((c) => RegExp(r'^\d{4}$').hasMatch(c)), isTrue);
  });

  test('SQL permission catalogue matches Permission enum', () {
    final sql = readMigration('_tenancy_and_permissions.sql');
    final rows = RegExp(r"\('([a-z_.]+)',\s+'(?:[^']|'')*',\s+(true|false)\)")
        .allMatches(sql)
        .map((m) => '${m[1]}:${m[2]}')
        .toSet();
    final expected =
        Permission.values
            .where((p) => p != Permission.platformAdmin) // a platform_admins row instead
            .map((p) => '${p.code}:${p.ownerOnly}')
            .toSet();
    expect(rows, expected);
  });

  test('SQL default role grants match defaultRolePermissions', () {
    final sql = readMigration('_tenancy_and_permissions.sql');
    final grants = RegExp(r"\('(manager|cashier)', '([a-z_.]+)'\)")
        .allMatches(sql)
        .map((m) => '${m[1]}:${m[2]}')
        .toSet();
    final expected = {
      for (final e in defaultRolePermissions.entries)
        for (final p in e.value) '${e.key.name}:${p.code}',
    };
    expect(grants, expected);
  });
}
