import 'package:decimal/decimal.dart';

import '../../../core/auth/session.dart';
import '../../../core/money/money.dart';
import '../../inventory/application/inventory_service.dart';
import '../../customers/application/receivables_service.dart';
import '../../customers/domain/receivables.dart';
import '../application/purchasing_service.dart';

/// Demo suppliers with one open purchase order, and customers with an unpaid
/// catering invoice. Development and demo mode only.
Future<void> seedDemoManagement({
  required PurchasingService purchasing,
  required ReceivablesService receivables,
  required InventoryService inventory,
  required AppSession owner,
  required AppSession manager,
  required DateTime today,
}) async {
  final meat = await purchasing.saveSupplier(
      actor: owner, name: 'Selayang Fresh Meats', contact: 'Encik Hafiz', phone: '012-338 4410', termsDays: 30);
  await purchasing.saveSupplier(
      actor: owner, name: 'Bakeri Roti Emas', contact: 'Puan Lim', phone: '03-5510 2288', termsDays: 14);
  await purchasing.saveSupplier(
      actor: owner, name: 'Minuman Borong Sdn Bhd', phone: '03-5191 7700', termsDays: 30);

  final patty = (await inventory.ingredients()).firstWhere((i) => i.name == 'Beef patty 100g');
  await purchasing.createPurchaseOrder(
    actor: owner,
    supplierId: meat.id,
    lines: [(ingredientId: patty.id, quantity: Decimal.fromInt(200), total: Money.parse('446.00'))],
    idempotencyKey: 'demo-po-1',
  );

  final events = await receivables.saveCustomer(
      actor: owner, name: 'Syarikat Maju Event', contact: 'Cik Farah', phone: '019-772 5103', termsDays: 14);
  await receivables.saveCustomer(actor: owner, name: 'Kolej Teknologi Shah Alam', termsDays: 30);
  await receivables.createInvoice(
    actor: manager,
    customerId: events.id,
    date: today.subtract(const Duration(days: 3)),
    lines: [
      InvoiceLine(description: '60 Classic Smash sets (catering)', revenueCode: '4000', amount: Money.parse('1080.00')),
      InvoiceLine(description: '60 soft drinks', revenueCode: '4100', amount: Money.parse('180.00')),
    ],
    idempotencyKey: 'demo-inv-1',
  );
}
