import '../../../core/auth/permissions.dart';

enum ReportGroup {
  sales('Sales'),
  expenses('Expenses'),
  inventory('Inventory'),
  payables('Suppliers and customers'),
  financial('Accounting');

  const ReportGroup(this.label);

  final String label;
}

/// Every report (docs/PLAN.md section 8). Reports marked [asAt] describe one
/// day, the end of the chosen range; the rest cover the whole range.
enum ReportKind {
  salesDaily('Daily sales', ReportGroup.sales),
  salesWeekly('Weekly sales', ReportGroup.sales),
  salesMonthly('Monthly sales', ReportGroup.sales),
  salesHourly('Sales by hour', ReportGroup.sales),
  salesByPayment('Sales by payment method', ReportGroup.sales),
  salesByCashier('Sales by cashier', ReportGroup.sales),
  productPerformance('Product performance', ReportGroup.sales),
  expensesByCategory('Expenses by category', ReportGroup.expenses),
  expensesBySupplier('Expenses by supplier', ReportGroup.expenses),
  expenseList('Expense list', ReportGroup.expenses),
  stockValuation('Inventory valuation', ReportGroup.inventory, asAt: true),
  stockMovements('Stock movements', ReportGroup.inventory),
  supplierBalances('Supplier invoices and ageing', ReportGroup.payables, asAt: true),
  supplierPayments('Supplier payments', ReportGroup.payables),
  customerBalances('Customer invoices and ageing', ReportGroup.payables, asAt: true),
  customerPayments('Customer payments', ReportGroup.payables),
  profitAndLoss('Statement of profit or loss', ReportGroup.financial),
  balanceSheet('Statement of financial position', ReportGroup.financial, asAt: true),
  equityChanges('Statement of changes in equity', ReportGroup.financial),
  cashFlow('Statement of cash flows', ReportGroup.financial),
  trialBalance('Trial balance', ReportGroup.financial, asAt: true),
  generalLedger('General ledger', ReportGroup.financial),
  generalJournal('General journal', ReportGroup.financial);

  const ReportKind(this.label, this.group, {this.asAt = false});

  final String label;
  final ReportGroup group;
  final bool asAt;

  Permission get permission =>
      group == ReportGroup.financial ? Permission.reportsFinancial : Permission.reportsOperational;
}
