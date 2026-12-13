import 'account.dart';

/// One row of the default chart of accounts (docs/PLAN.md section 5).
///
/// The SQL seed in supabase/migrations is generated from this list by
/// `tool/gen_chart_sql.dart`, and a test checks the two never drift.
class ChartTemplate {
  const ChartTemplate(
    this.code,
    this.name,
    this.type,
    this.subtype,
    this.normal,
    this.cashFlow, {
    this.system = false,
  });

  final String code;
  final String name;
  final AccountType type;
  final AccountSubtype subtype;
  final NormalBalance normal;
  final CashFlowCategory cashFlow;
  final bool system;
}

const _a = AccountType.asset;
const _l = AccountType.liability;
const _e = AccountType.equity;
const _r = AccountType.revenue;
const _x = AccountType.expense;
const _dr = NormalBalance.debit;
const _cr = NormalBalance.credit;
const _cash = CashFlowCategory.cash;
const _op = CashFlowCategory.operating;
const _inv = CashFlowCategory.investing;
const _fin = CashFlowCategory.financing;
const _ca = AccountSubtype.currentAsset;
const _nca = AccountSubtype.nonCurrentAsset;
const _cl = AccountSubtype.currentLiability;
const _ncl = AccountSubtype.nonCurrentLiability;
const _opx = AccountSubtype.operatingExpense;

const defaultChartOfAccounts = <ChartTemplate>[
  // Assets
  ChartTemplate('1000', 'Cash on Hand', _a, _ca, _dr, _cash, system: true),
  ChartTemplate('1010', 'Petty Cash', _a, _ca, _dr, _cash),
  ChartTemplate('1020', 'Cash Float', _a, _ca, _dr, _cash),
  ChartTemplate('1100', 'Bank Account', _a, _ca, _dr, _cash, system: true),
  ChartTemplate('1110', 'Payment Clearing: Card', _a, _ca, _dr, _op, system: true),
  ChartTemplate('1120', 'Payment Clearing: DuitNow / e-Wallet', _a, _ca, _dr, _op, system: true),
  ChartTemplate('1200', 'Accounts Receivable', _a, _ca, _dr, _op, system: true),
  ChartTemplate('1300', 'Inventory: Food Ingredients', _a, _ca, _dr, _op, system: true),
  ChartTemplate('1310', 'Inventory: Beverages', _a, _ca, _dr, _op),
  ChartTemplate('1320', 'Inventory: Packaging', _a, _ca, _dr, _op),
  ChartTemplate('1400', 'Prepaid Rent', _a, _ca, _dr, _op),
  ChartTemplate('1410', 'Prepaid Expenses', _a, _ca, _dr, _op),
  ChartTemplate('1420', 'Deposits Paid', _a, _ca, _dr, _op),
  ChartTemplate('1500', 'Kitchen Equipment', _a, _nca, _dr, _inv),
  ChartTemplate('1510', 'Furniture and Fittings', _a, _nca, _dr, _inv),
  ChartTemplate('1520', 'Computers and POS Hardware', _a, _nca, _dr, _inv),
  ChartTemplate('1530', 'Renovation and Leasehold Improvements', _a, _nca, _dr, _inv),
  ChartTemplate('1540', 'Motor Vehicles', _a, _nca, _dr, _inv),
  ChartTemplate('1590', 'Accumulated Depreciation', _a, AccountSubtype.contraAsset, _cr, _op, system: true),
  // Liabilities
  ChartTemplate('2000', 'Accounts Payable', _l, _cl, _cr, _op, system: true),
  ChartTemplate('2100', 'Accrued Expenses', _l, _cl, _cr, _op),
  ChartTemplate('2110', 'Salaries Payable', _l, _cl, _cr, _op, system: true),
  ChartTemplate('2200', 'SST Payable', _l, _cl, _cr, _op, system: true),
  ChartTemplate('2210', 'Income Tax Payable', _l, _cl, _cr, _op),
  ChartTemplate('2300', 'EPF Payable', _l, _cl, _cr, _op),
  ChartTemplate('2310', 'SOCSO Payable', _l, _cl, _cr, _op),
  ChartTemplate('2320', 'EIS Payable', _l, _cl, _cr, _op),
  ChartTemplate('2400', 'Customer Deposits and Unearned Revenue', _l, _cl, _cr, _op),
  ChartTemplate('2500', 'Short-term Loans', _l, _cl, _cr, _fin),
  ChartTemplate('2600', 'Long-term Loans', _l, _ncl, _cr, _fin),
  // Equity
  ChartTemplate('3000', "Owner's Capital", _e, AccountSubtype.equity, _cr, _fin, system: true),
  ChartTemplate('3100', "Owner's Drawings", _e, AccountSubtype.contraEquity, _dr, _fin, system: true),
  ChartTemplate('3200', 'Retained Earnings', _e, AccountSubtype.equity, _cr, _fin, system: true),
  ChartTemplate('3900', 'Opening Balance Equity', _e, AccountSubtype.equity, _cr, _fin, system: true),
  // Revenue
  ChartTemplate('4000', 'Food Sales', _r, AccountSubtype.operatingRevenue, _cr, _op, system: true),
  ChartTemplate('4100', 'Beverage Sales', _r, AccountSubtype.operatingRevenue, _cr, _op, system: true),
  ChartTemplate('4200', 'Other Revenue', _r, AccountSubtype.operatingRevenue, _cr, _op),
  ChartTemplate('4800', 'Sales Discounts', _r, AccountSubtype.contraRevenue, _dr, _op, system: true),
  ChartTemplate('4900', 'Sales Returns and Allowances', _r, AccountSubtype.contraRevenue, _dr, _op, system: true),
  // Cost of sales
  ChartTemplate('5000', 'Cost of Goods Sold: Food', _x, AccountSubtype.costOfSales, _dr, _op, system: true),
  ChartTemplate('5010', 'Cost of Goods Sold: Beverages', _x, AccountSubtype.costOfSales, _dr, _op, system: true),
  ChartTemplate('5020', 'Cost of Goods Sold: Packaging', _x, AccountSubtype.costOfSales, _dr, _op),
  ChartTemplate('5100', 'Inventory Waste and Spoilage', _x, AccountSubtype.costOfSales, _dr, _op, system: true),
  ChartTemplate('5110', 'Inventory Shrinkage', _x, AccountSubtype.costOfSales, _dr, _op, system: true),
  // Operating expenses
  ChartTemplate('6000', 'Rent Expense', _x, _opx, _dr, _op),
  ChartTemplate('6100', 'Electricity Expense', _x, _opx, _dr, _op),
  ChartTemplate('6110', 'Water Expense', _x, _opx, _dr, _op),
  ChartTemplate('6120', 'Gas Expense', _x, _opx, _dr, _op),
  ChartTemplate('6130', 'Telephone and Internet', _x, _opx, _dr, _op),
  ChartTemplate('6200', 'Salary Expense', _x, _opx, _dr, _op, system: true),
  ChartTemplate('6210', 'Wages', _x, _opx, _dr, _op),
  ChartTemplate('6220', 'Overtime Expense', _x, _opx, _dr, _op),
  ChartTemplate('6230', 'Employer EPF Contributions', _x, _opx, _dr, _op),
  ChartTemplate('6240', 'Employer SOCSO and EIS Contributions', _x, _opx, _dr, _op),
  ChartTemplate('6250', 'Staff Welfare and Meals', _x, _opx, _dr, _op),
  ChartTemplate('6300', 'Marketing and Advertising', _x, _opx, _dr, _op),
  ChartTemplate('6400', 'Transportation and Delivery', _x, _opx, _dr, _op),
  ChartTemplate('6410', 'Fuel', _x, _opx, _dr, _op),
  ChartTemplate('6500', 'Repairs and Maintenance', _x, _opx, _dr, _op),
  ChartTemplate('6510', 'Cleaning and Pest Control', _x, _opx, _dr, _op),
  ChartTemplate('6600', 'Packaging Expense', _x, _opx, _dr, _op),
  ChartTemplate('6700', 'Merchant and Card Processing Fees', _x, _opx, _dr, _op, system: true),
  ChartTemplate('6710', 'Bank Charges', _x, _opx, _dr, _op),
  ChartTemplate('6720', 'Delivery Platform Commission', _x, _opx, _dr, _op),
  ChartTemplate('6800', 'Licences and Permits', _x, _opx, _dr, _op),
  ChartTemplate('6810', 'Insurance', _x, _opx, _dr, _op),
  ChartTemplate('6820', 'Professional and Accounting Fees', _x, _opx, _dr, _op),
  ChartTemplate('6830', 'Printing and Stationery', _x, _opx, _dr, _op),
  ChartTemplate('6840', 'Software Subscriptions', _x, _opx, _dr, _op),
  ChartTemplate('6900', 'Depreciation Expense', _x, _opx, _dr, _op),
  ChartTemplate('6990', 'Other Expenses', _x, _opx, _dr, _op, system: true),
  // Other income and expenses
  ChartTemplate('7000', 'Other Income', _r, AccountSubtype.otherIncome, _cr, _op),
  ChartTemplate('7100', 'Interest Expense', _x, AccountSubtype.otherExpense, _dr, _fin),
  ChartTemplate('7200', 'Rounding Adjustment', _x, AccountSubtype.otherExpense, _dr, _op, system: true),
];
