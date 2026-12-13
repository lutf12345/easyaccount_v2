import 'dart:io';

import 'package:eazy_accounting/features/accounting/application/accounting_service.dart';
import 'package:eazy_accounting/features/accounting/domain/account.dart';
import 'package:eazy_accounting/features/accounting/domain/statements.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 4 migration repeats account rules and cash flow groupings from
/// the Dart code. These tests fail if the two drift apart.
void main() {
  final sql = File('supabase/migrations/20261213000700_accounting.sql').readAsStringSync();

  String body(String function) {
    final start = sql.indexOf('function public.$function(');
    expect(start, isNot(-1), reason: function);
    return sql.substring(start, sql.indexOf(r'$$;', start));
  }

  test('cash flow groups customers and employees by the same accounts', () {
    final cf = body('cash_flow');
    for (final code in [...Books.customerCodes, ...Books.employeeCodes]) {
      expect(cf, contains("'$code'"), reason: code);
    }
    expect(cf, contains("code like '62%'"));
  });

  test('closing and opening balances use the same equity accounts', () {
    expect(body('close_financial_year'), contains("'${AccountingService.retainedEarnings}'"));
    expect(body('post_opening_balances'), contains("'${AccountingService.openingBalanceEquity}'"));
    expect(body('equity_changes'), contains("'${AccountingService.retainedEarnings}'"));
  });

  test('every subtype maps to the same type, side and code range', () {
    final kind = body('check_account_kind');
    for (final s in AccountSubtype.values) {
      final credit = RegExp(r"when new\.subtype in \(([^)]*)\) then 'credit'", dotAll: true)
          .firstMatch(kind)![1]!;
      expect(credit.contains("'${s.dbName}'"), s.normalBalance == NormalBalance.credit, reason: s.name);
      if (s.type != AccountType.expense) {
        final typeLine = RegExp("when new\\.subtype in \\(([^)]*)\\) then '${s.type.name}'")
            .firstMatch(kind)![1]!;
        expect(typeLine, contains("'${s.dbName}'"), reason: s.name);
      }
      final prefixes = RegExp("when '${s.type.name}' then array\\[([^\\]]*)\\]").firstMatch(kind)?[1] ??
          RegExp(r"else array\[([^\]]*)\]").firstMatch(kind)![1]!;
      expect({for (final m in RegExp(r"'(\d)'").allMatches(prefixes)) m[1]!}, s.codePrefixes,
          reason: s.name);
    }
  });
}
