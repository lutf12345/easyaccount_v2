import 'dart:io';

import 'package:eazy_accounting/features/inventory/application/inventory_service.dart';
import 'package:eazy_accounting/features/inventory/domain/inventory.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 3 migration repeats account mappings, movement types and
/// limits from the Dart code. These tests fail if the two drift apart.
void main() {
  final sql = File('supabase/migrations/20261213000600_inventory.sql').readAsStringSync();

  String snake(String camel) =>
      camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  Map<String, String> caseMap(String function) {
    final start = sql.indexOf('function public.$function(');
    expect(start, isNot(-1), reason: function);
    final body = sql.substring(start, sql.indexOf(r'$$;', start));
    return {
      for (final m in RegExp(r"when '(\w+)' then '(\d{4})'").allMatches(body)) m[1]!: m[2]!,
    };
  }

  test('inventory accounts post cost of goods sold to the same accounts', () {
    expect(caseMap('inventory_cogs_code'), {
      for (final a in InventoryAccount.values) a.code: a.cogsCode,
    });
  });

  test('opening, waste and shrinkage use the same accounts', () {
    expect(caseMap('stock_contra_code'), {
      'opening': StockAccounts.openingEquity,
      'waste': StockAccounts.waste,
      'shrinkage': StockAccounts.shrinkage,
    });
  });

  test('movement types and base units match', () {
    final types = RegExp(r"type in \(\s*([^)]*)\)\)").firstMatch(sql)![1]!;
    expect(RegExp(r"'(\w+)'").allMatches(types).map((m) => m[1]).toSet(),
        {for (final t in MovementType.values) snake(t.name)});
    final units = RegExp(r"base_unit in \(([^)]*)\)").firstMatch(sql)![1]!;
    expect(RegExp(r"'(\w+)'").allMatches(units).map((m) => m[1]).toSet(),
        {for (final u in BaseUnit.values) u.symbol});
  });

  test('unusual movements and expiry warnings use the same limits', () {
    expect(sql, contains('abs(v_value) > ${InventoryService.unusualValue.value.toBigInt()}'));
    expect(sql, contains('public.business_today(i.business_id) + ${InventoryService.expiryWarningDays}'));
  });
}
