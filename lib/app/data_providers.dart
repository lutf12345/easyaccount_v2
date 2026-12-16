import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/audit/audit_log.dart';
import '../core/auth/approval.dart';
import '../core/auth/auth_providers.dart';
import '../core/auth/permissions.dart';
import '../core/auth/session.dart';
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

// Each shop has its own records. The `_...Of` families keep one store per
// shop; the public providers pick the signed-in user's shop. Those, and the
// lists built on them, are autoDispose so that nothing from one shop is
// still loaded when someone signs in to another.
final _salesRepositoryOf =
    Provider.family<InMemorySalesRepository, String>((ref, shop) => InMemorySalesRepository());

final salesRepositoryProvider = Provider.autoDispose<InMemorySalesRepository>(
    (ref) => ref.watch(_salesRepositoryOf(ref.watch(currentShopIdProvider))));

final _productRepositoryOf = Provider.family<ProductRepository, String>((ref, shop) =>
    InMemoryProductRepository(hasSales: ref.watch(_salesRepositoryOf(shop)).hasSales));

final productRepositoryProvider = Provider.autoDispose<ProductRepository>(
    (ref) => ref.watch(_productRepositoryOf(ref.watch(currentShopIdProvider))));

final _expenseRepositoryOf =
    Provider.family<InMemoryExpenseRepository, String>((ref, shop) => InMemoryExpenseRepository());

final expenseRepositoryProvider = Provider.autoDispose<InMemoryExpenseRepository>(
    (ref) => ref.watch(_expenseRepositoryOf(ref.watch(currentShopIdProvider))));

final _inventoryRepositoryOf =
    Provider.family<InMemoryInventoryRepository, String>((ref, shop) => InMemoryInventoryRepository());

final inventoryRepositoryProvider = Provider.autoDispose<InMemoryInventoryRepository>(
    (ref) => ref.watch(_inventoryRepositoryOf(ref.watch(currentShopIdProvider))));

final _inventoryServiceOf = Provider.family<InventoryService, String>((ref, shop) => InventoryService(
      ledger: ref.watch(ledgerRepositoryOf(shop)),
      repo: ref.watch(_inventoryRepositoryOf(shop)),
      products: ref.watch(_productRepositoryOf(shop)),
      audit: ref.watch(auditLogProvider),
      clock: ref.watch(clockProvider),
      policy: () => ref.read(permissionPolicyProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

final inventoryServiceProvider = Provider.autoDispose<InventoryService>(
    (ref) => ref.watch(_inventoryServiceOf(ref.watch(currentShopIdProvider))));

final _savedTaxSettings = Provider<Map<String, TaxSettings>>((ref) => {});

/// SST settings (PRD 4.1). Off by default; only the owner changes them.
class TaxSettingsController extends Notifier<TaxSettings> {
  @override
  TaxSettings build() =>
      ref.read(_savedTaxSettings)[ref.watch(currentShopIdProvider)] ?? TaxSettings.off;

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
    ref.read(_savedTaxSettings)[session.business.id] = settings;
    ref.read(auditLogProvider).record('settings.tax_changed',
        actorId: session.user.id, details: {'tax': settings.toString()});
  }
}

final taxSettingsProvider =
    NotifierProvider<TaxSettingsController, TaxSettings>(TaxSettingsController.new);

/// Demo approval PINs, shown on the sign-in screen: owner 1111, manager 2222.
const demoApprovalPins = {Role.owner: '1111', Role.manager: '2222'};

final _approvalServiceOf = Provider.family<ApprovalService, String>((ref, shop) {
  final auth = ref.watch(authRepositoryProvider);
  return ApprovalService(
    approvers: [
      if (auth.isDemo)
        for (final s in auth.demoSessions)
          if (s.business.id == shop)
            if (demoApprovalPins[s.role] case final pin?)
              ApproverCredential.fromPin(userId: s.user.id, role: s.role, pin: pin),
    ],
    policy: () => ref.read(permissionPolicyProvider),
    clock: ref.watch(clockProvider),
  );
});

final approvalServiceProvider = Provider.autoDispose<ApprovalService>(
    (ref) => ref.watch(_approvalServiceOf(ref.watch(currentShopIdProvider))));

SalesService _salesService(Ref ref, String shop, Clock clock) => SalesService(
      ledger: ref.watch(ledgerRepositoryOf(shop)),
      sales: ref.watch(_salesRepositoryOf(shop)),
      products: ref.watch(_productRepositoryOf(shop)),
      inventory: ref.watch(_inventoryServiceOf(shop)),
      approvals: ref.watch(_approvalServiceOf(shop)),
      audit: ref.watch(auditLogProvider),
      clock: clock,
      taxSettings: () => ref.read(taxSettingsProvider),
      policy: () => ref.read(permissionPolicyProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    );

final _salesServiceOf = Provider.family<SalesService, String>(
    (ref, shop) => _salesService(ref, shop, ref.watch(clockProvider)));

final salesServiceProvider = Provider.autoDispose<SalesService>(
    (ref) => ref.watch(_salesServiceOf(ref.watch(currentShopIdProvider))));

final _expenseServiceOf = Provider.family<ExpenseService, String>((ref, shop) => ExpenseService(
      ledger: ref.watch(ledgerRepositoryOf(shop)),
      expenses: ref.watch(_expenseRepositoryOf(shop)),
      audit: ref.watch(auditLogProvider),
      clock: ref.watch(clockProvider),
      policy: () => ref.read(permissionPolicyProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

final expenseServiceProvider = Provider.autoDispose<ExpenseService>(
    (ref) => ref.watch(_expenseServiceOf(ref.watch(currentShopIdProvider))));

/// Fills the demo business with a menu, stock and recipes, a week of
/// sales and two expenses.
/// Safe to call more than once: it seeds only an empty menu.
/// Screens wait for it before loading data.
final demoDataProvider = FutureProvider.autoDispose<void>(
    (ref) => ref.watch(_demoDataOf(ref.watch(currentShopIdProvider)).future));

final _demoDataOf = FutureProvider.family<void, String>((ref, shop) async {
  final auth = ref.watch(authRepositoryProvider);
  final products = ref.watch(_productRepositoryOf(shop));
  // A newly registered shop starts empty.
  if (shop != DemoAuthRepository.demoBusiness.id) return;
  if (!auth.isDemo || (await products.categories()).isNotEmpty) return;

  await seedDemoMenu(products);

  final sessions = auth.demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);
  final today = dateOnly(ref.read(clockProvider)());

  await seedDemoInventory(
    inventory: ref.read(_inventoryServiceOf(shop)),
    menu: await products.products(),
    owner: owner,
    openingDate: today.subtract(const Duration(days: 7)),
    today: today,
  );

  await seedDemoSales(
    today: today,
    menu: await products.products(),
    cashier: cashier,
    serviceAt: (clock) => _salesService(ref, shop, clock),
  );

  final expenses = ref.read(_expenseServiceOf(shop));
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
    purchasing: ref.read(_purchasingServiceOf(shop)),
    receivables: ref.read(_receivablesServiceOf(shop)),
    inventory: ref.read(_inventoryServiceOf(shop)),
    owner: owner,
    manager: manager,
    today: today,
  );
});

final _purchasingServiceOf = Provider.family<PurchasingService, String>((ref, shop) => PurchasingService(
      ledger: ref.watch(ledgerRepositoryOf(shop)),
      inventory: ref.watch(_inventoryServiceOf(shop)),
      policy: () => ref.read(permissionPolicyProvider),
      clock: ref.watch(clockProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));

final purchasingServiceProvider = Provider.autoDispose<PurchasingService>(
    (ref) => ref.watch(_purchasingServiceOf(ref.watch(currentShopIdProvider))));

final receivablesServiceProvider = Provider.autoDispose<ReceivablesService>(
    (ref) => ref.watch(_receivablesServiceOf(ref.watch(currentShopIdProvider))));

final _receivablesServiceOf = Provider.family<ReceivablesService, String>((ref, shop) => ReceivablesService(
      ledger: ref.watch(ledgerRepositoryOf(shop)),
      policy: () => ref.read(permissionPolicyProvider),
      taxSettings: () => ref.read(taxSettingsProvider),
      onChanged: () => ref.read(dataRevisionProvider.notifier).bump(),
    ));
