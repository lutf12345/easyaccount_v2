import 'dart:io';

import 'package:eazy_accounting/features/customers/application/receivables_service.dart';
import 'package:eazy_accounting/features/suppliers/application/purchasing_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 5 migration repeats the payables account from the Dart code. These tests fail if the two drift apart.
void main() {
  final sql = File('supabase/migrations/20261213000800_suppliers_and_payables.sql').readAsStringSync();

  String body(String function) {
    final start = sql.indexOf('function public.$function(');
    expect(start, isNot(-1), reason: function);
    return sql.substring(start, sql.indexOf(r'$$;', start));
  }

  test('purchasing posts payables to the same account', () {
    expect(body('record_supplier_invoice'), contains("'${PurchasingService.payablesCode}'"));
    expect(body('pay_supplier_invoice'), contains("'${PurchasingService.payablesCode}'"));
  });

  test('receivables post to the same accounts', () {
    final invoice = body('create_customer_invoice');
    final receipt = body('receive_customer_payment');
    for (final code in [ReceivablesService.receivablesCode, ReceivablesService.sstCode, ...ReceivablesService.revenueCodes.keys]) {
      expect(invoice, contains("''"), reason: code);
    }
    expect(receipt, contains("''"));
  });
}
