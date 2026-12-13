import 'dart:math';

import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../products/domain/product.dart';
import '../application/sales_service.dart';
import '../domain/sale.dart';
import '../domain/sale_calculator.dart';

/// A week of believable trade for the demo dashboard: 8 to 14 orders a day
/// on each of the six days before [today], rung up by the demo cashier
/// through the real [SalesService], so every sale is posted to the ledger.
/// Today starts empty. Demo mode only.
Future<void> seedDemoSales({
  required DateTime today,
  required List<Product> menu,
  required AppSession cashier,
  required SalesService Function(Clock clock) serviceAt,
}) async {
  final random = Random(2026);
  const methods = [
    PaymentMethod.cash,
    PaymentMethod.cash,
    PaymentMethod.duitnowQr,
    PaymentMethod.duitnowQr,
    PaymentMethod.card,
  ];
  final day0 = dateOnly(today);

  for (var back = 6; back >= 1; back--) {
    final day = day0.subtract(Duration(days: back));
    final orders = 8 + random.nextInt(7);
    for (var n = 0; n < orders; n++) {
      final at = day.add(Duration(hours: 11, minutes: n * 45 + random.nextInt(30)));
      final picks = <String, int>{};
      final lineCount = 1 + random.nextInt(3);
      for (var i = 0; i < lineCount; i++) {
        final p = menu[random.nextInt(menu.length)];
        picks[p.id] = (picks[p.id] ?? 0) + 1 + random.nextInt(2);
      }
      final method = methods[random.nextInt(methods.length)];
      await serviceAt(() => at).completeSale(
        actor: cashier,
        items: [for (final e in picks.entries) SaleItemRequest(e.key, e.value)],
        method: method,
        tendered: method == PaymentMethod.cash ? Money.parse('200.00') : null,
        idempotencyKey: 'demo-sale-$back-$n',
      );
    }
  }
}
