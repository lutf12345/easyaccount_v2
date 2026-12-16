import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/clock.dart';
import '../../accounting/application/accounting_providers.dart';
import '../domain/books_health.dart';
import '../domain/report_builder.dart';
import '../domain/report_kind.dart';
import '../domain/report_table.dart';

/// Every record the reports read. Reloads when the books change.
final reportDataProvider = FutureProvider.autoDispose<ReportData>((ref) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  final books = await ref.watch(accountingServiceProvider).books();
  final salesRepo = ref.watch(salesRepositoryProvider);
  final sales = await salesRepo.list();
  final inventory = ref.watch(inventoryServiceProvider);
  final purchasing = ref.watch(purchasingServiceProvider);
  final receivables = ref.watch(receivablesServiceProvider);
  return ReportData(
    books: books,
    sales: sales,
    refunds: [for (final s in sales) ...await salesRepo.refundsFor(s.id)],
    expenses: await ref.watch(expenseServiceProvider).list(),
    ingredients: await inventory.ingredients(),
    movements: await inventory.movements(),
    suppliers: purchasing.suppliers(),
    supplierInvoices: purchasing.invoices(),
    purchaseOrders: purchasing.purchaseOrders(),
    customers: receivables.customers(),
    customerInvoices: receivables.invoices(),
  );
});

/// One report for a date range. Refuses reports the role may not see.
final reportProvider = FutureProvider.autoDispose
    .family<ReportTable, ({ReportKind kind, DateTimeRange range})>((ref, q) async {
  if (!ref.watch(currentPermissionsProvider).contains(q.kind.permission)) {
    throw StateError('You are not allowed to see this report.');
  }
  final data = await ref.watch(reportDataProvider.future);
  return buildReport(q.kind, data, from: q.range.start, to: q.range.end);
});

final booksHealthProvider = FutureProvider.autoDispose<List<HealthCheck>>((ref) async {
  if (!ref.watch(currentPermissionsProvider).contains(Permission.reportsFinancial)) {
    throw StateError('You are not allowed to see this page.');
  }
  return checkBooks(await ref.watch(reportDataProvider.future), today: ref.watch(clockProvider)());
});
