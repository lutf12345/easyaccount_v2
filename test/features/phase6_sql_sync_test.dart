import 'dart:io';

import 'package:eazy_accounting/features/customers/application/receivables_service.dart';
import 'package:eazy_accounting/features/inventory/domain/inventory.dart';
import 'package:eazy_accounting/features/suppliers/application/purchasing_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 6 migration repeats the control accounts from the Dart code and
/// must guard every report. These tests fail if that drifts.
void main() {
  final sql = File('supabase/migrations/20261213000900_reports.sql').readAsStringSync();
  final functions = {
    for (final part in sql.split('create or replace function public.').skip(1))
      part.substring(0, part.indexOf('(')): part.substring(0, part.indexOf(r'$$;')),
  };

  test('books health checks the same control accounts', () {
    final health = functions['books_health']!;
    for (final code in [
      PurchasingService.payablesCode,
      ReceivablesService.receivablesCode,
      for (final a in InventoryAccount.values) a.code,
    ]) {
      expect(health, contains("'$code'"), reason: code);
    }
  });

  test('every report checks permission, or is closed to callers', () {
    expect(functions, hasLength(13));
    functions.forEach((name, body) {
      final guarded = body.contains('perform public.require_');
      final closed = RegExp('revoke execute on function public\\.$name\\([^)]*\\) from public, anon, authenticated')
          .hasMatch(sql);
      expect(guarded || closed, isTrue, reason: name);
    });
  });
}
