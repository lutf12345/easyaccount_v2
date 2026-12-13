import 'dart:io';

import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:eazy_accounting/features/products/domain/product.dart';
import 'package:eazy_accounting/features/sales/domain/sale_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 2 migration repeats a few mappings from the Dart code. These
/// tests fail if the two drift apart.
void main() {
  final sql = File('supabase/migrations/20261213000500_products_sales_expenses.sql')
      .readAsStringSync();

  String snake(String camel) =>
      camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  /// `when 'x' then 'nnnn'` pairs inside the named SQL function.
  Map<String, String> caseMap(String function) {
    final start = sql.indexOf('function public.$function(');
    expect(start, isNot(-1), reason: function);
    final body = sql.substring(start, sql.indexOf(r'$$;', start));
    return {
      for (final m in RegExp(r"when '(\w+)' then '(\d{4})'").allMatches(body)) m[1]!: m[2]!,
    };
  }

  test('payment methods post to the same accounts', () {
    expect(caseMap('payment_account_code'), {
      for (final m in PaymentMethod.values) snake(m.name): m.accountCode,
    });
  });

  test('expense "paid from" options credit the same accounts', () {
    expect(caseMap('expense_paid_from_code'), {
      for (final p in ExpensePaidFrom.values) p.name: p.accountCode,
    });
  });

  test('default expense categories match', () {
    final start = sql.indexOf('function public.seed_expense_categories(');
    final body = sql.substring(start, sql.indexOf(r'$$;', start));
    final rows = [
      for (final m in RegExp(r"\('([^']+)', '(\d{4})'\)").allMatches(body)) (m[1]!, m[2]!),
    ];
    expect(rows, defaultExpenseCategories);
  });

  test('category revenue accounts match', () {
    final m = RegExp(r"revenue_account_code in \(([^)]*)\)").firstMatch(sql)!;
    final codes = RegExp(r"'(\d{4})'").allMatches(m[1]!).map((x) => x[1]).toSet();
    expect(codes, revenueAccountChoices.keys.toSet());
  });

  test('sale, refund and rounding accounts match the service', () {
    final service =
        File('lib/features/sales/application/sales_service.dart').readAsStringSync();
    for (final (name, code) in [
      ('_discountAccount', '4800'),
      ('_returnsAccount', '4900'),
      ('_taxAccount', '2200'),
      ('_roundingAccount', '7200'),
    ]) {
      expect(service, contains("$name = '$code'"), reason: name);
      expect(sql, contains("'code', '$code'"), reason: code);
    }
  });
}
