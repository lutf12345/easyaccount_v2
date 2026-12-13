import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/audit/audit_log.dart';
import '../core/auth/approval.dart';
import '../core/auth/auth_providers.dart';
import '../core/auth/permissions.dart';
import '../core/clock.dart';
import '../core/money/money.dart';
import '../features/accounting/application/ledger_providers.dart';
import '../features/expenses/application/expense_service.dart';
import '../features/expenses/data/in_memory_expense_repository.dart';
import '../features/expenses/domain/expense.dart';
import '../features/inventory/application/inventory_service.dart';
import '../features/inventory/data/demo_inventory.dart';
import '../features/inventory/data/in_memory_inventory_repository.dart';
import '../features/products/data/demo_menu.dart';
import '../features/products/data/in_memory_product_repository.dart';
import '../features/products/domain/product.dart';
import '../features/sales/application/sales_service.dart';
import '../features/sales/data/demo_sales_seed.dart';
import '../features/sales/data/in_memory_sales_repository.dart';
import '../features/sales/domain/sale_calculator.dart';
import '../features/suppliers/application/purchasing_service.dart';
import '../features/customers/application/receivables_service.dart';
import '../features/suppliers/data/demo_management.dart';

/// Goes up by one whenever a sale, refund, void or expense changes the
/// books. Lists and the dashboard watch it so they reload.
class DataRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataRevisionProvider = NotifierProvider<DataRevision, int>(DataRevision.new);

final salesRepositoryProvider =
    Provider<InMemorySalesRepository>((ref) => InMemorySalesRepository());

final productRepositoryProvider = Provider<ProductRepository>((ref) =>
    InMemoryProductRepository(hasSales: ref.watch(salesRepositoryProvider).hasSales));

final expenseRepositoryProvider =
    Provider<InMemoryExpenseRepository>((ref) => InMemoryExpenseRepository());

final inventoryRepositoryProvider =
    Provider<InMemoryInventoryRepository>((ref) => InMemoryInventoryRepository());

final inventoryServiceProvider = Provider<InventoryService>((ref) => InventoryService(
      ledger: ref.watch(ledgerRepositoryProvider),
      repo: ref.watch(inventoryRepositoryProvider),
      products: ref.watch(productRepositoryProvider),
      audit: ref.watch(auditLogProvider),
      clock: ref.watch(clockProvider),
      policy: () => ref.read(permissionPolicyProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

/// SST settings (PRD 4.1). Off by default; only the owner changes them.
class TaxSettingsController extends Notifier<TaxSettings> {
  @override
  TaxSettings build() => TaxSettings.off;

  void update(TaxSettings settings) {
    final session = ref.read(sessionProvider);
    if (session == null ||
        !ref.read(permissionPolicyProvider).allows(session.role, Permission.settingsManage)) {
      throw StateError('Only the owner can change tax settings.');
    }
    if (settings.enabled && (settings.ratePercent <= 0 || settings.ratePercent > 100)) {
      throw ArgumentError('Enter a tax rate between 0 and 100 percent.');
    }
    state = settings;
    ref.read(auditLogProvider).record('settings.tax_changed',
        actorId: session.user.id, details: {'tax': settings.toString()});
  }
}

final taxSettingsProvider =
    NotifierProvider<TaxSettingsController, TaxSettings>(TaxSettingsController.new);

/// Demo approval PINs, shown on the sign-in screen: owner 1111, manager 2222.
const demoApprovalPins = {Role.owner: '1111', Role.manager: '2222'};

final approvalServiceProvider = Provider<ApprovalService>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return ApprovalService(
    approvers: [
      if (auth.isDemo)
        for (final s in auth.demoSessions)
          if (demoApprovalPins[s.role] case final pin?)
            ApproverCredential.fromPin(userId: s.user.id, role: s.role, pin: pin),
    ],
    policy: () => ref.read(permissionPolicyProvider),
    clock: ref.watch(clockProvider),
  );
});

SalesService _salesService(Ref ref, Clock clock) => SalesService(
      ledger: ref.watch(ledgerRepositoryProvider),
      sales: ref.watch(salesRepositoryProvider),
      products: ref.watch(productRepositoryProvider),
      inventory: ref.watch(inventoryServiceProvider),
      approvals: ref.watch(approvalServiceProvider),
      audit: ref.watch(auditLogProvider),
      clock: clock,
      taxSettings: () => ref.read(taxSettingsProvider),
      policy: () => ref.read(permissionPolicyProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    );

final salesServiceProvider =
    Provider<SalesService>((ref) => _salesService(ref, ref.watch(clockProvider)));

final expenseServiceProvider = Provider<ExpenseService>((ref) => ExpenseService(
      ledger: ref.watch(ledgerRepositoryProvider),
      expenses: ref.watch(expenseRepositoryProvider),
      audit: ref.watch(auditLogProvider),
      clock: ref.watch(clockProvider),
      policy: () => ref.read(permissionPolicyProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

/// Fills the demo business with a menu, stock and recipes, a week of
/// sales and two expenses.
/// Safe to call more than once: it seeds only an empty menu.
/// Screens wait for it before loading data.
final demoDataProvider = FutureProvider<void>((ref) async {
  final auth = ref.watch(authRepositoryProvider);
  final products = ref.watch(productRepositoryProvider);
  if (!auth.isDemo || (await products.categories()).isNotEmpty) return;

  await seedDemoMenu(products);

  final sessions = auth.demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);
  final today = dateOnly(ref.read(clockProvider)());

  await seedDemoInventory(
    inventory: ref.read(inventoryServiceProvider),
    menu: await products.products(),
    owner: owner,
    openingDate: today.subtract(const Duration(days: 7)),
    today: today,
  );

  await seedDemoSales(
    today: today,
    menu: await products.products(),
    cashier: cashier,
    serviceAt: (clock) => _salesService(ref, clock),
  );

  final expenses = ref.read(expenseServiceProvider);
  final categories = {for (final c in await expenses.categories()) c.name: c.id};
  await expenses.submit(
    actor: owner,
    approveNow: true,
    idempotencyKey: 'demo-expense-1',
    input: ExpenseInput(
      name: 'Weekly beef patties and buns',
      categoryId: categories['Ingredients']!,
      amount: Money.parse('486.40'),
      date: today.subtract(const Duration(days: 3)),
      paidFrom: ExpensePaidFrom.bank,
      supplierName: 'Selayang Fresh Meats Sdn Bhd',
      description: '',
    ),
  );
  await expenses.submit(
    actor: manager,
    idempotencyKey: 'demo-expense-2',
    input: ExpenseInput(
      name: 'Fryer thermostat repair',
      categoryId: categories['Maintenance']!,
      amount: Money.parse('180.00'),
      date: today.subtract(const Duration(days: 1)),
      paidFrom: ExpensePaidFrom.cash,
      supplierName: 'Kedai Peralatan Dapur',
      description: 'Replaced thermostat on fryer 2',
    ),
  );

  await seedDemoManagement(
    purchasing: ref.read(purchasingServiceProvider),
    receivables: ref.read(receivablesServiceProvider),
    inventory: ref.read(inventoryServiceProvider),
    owner: owner,
    manager: manager,
    today: today,
  );
});

final purchasingServiceProvider = Provider<PurchasingService>((ref) => PurchasingService(
      ledger: ref.watch(ledgerRepositoryProvider),
      inventory: ref.watch(inventoryServiceProvider),
      policy: () => ref.read(permissionPolicyProvider),
      clock: ref.watch(clockProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

final receivablesServiceProvider = Provider<ReceivablesService>((ref) => ReceivablesService(
      ledger: ref.watch(ledgerRepositoryProvider),
      policy: () => ref.read(permissionPolicyProvider),
      taxSettings: () => ref.read(taxSettingsProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));
