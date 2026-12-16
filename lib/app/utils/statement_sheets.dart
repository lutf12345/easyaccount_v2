import '../../l10n/l10n.dart';
import '../model/report/statement_models.dart';
import 'money.dart';

/// A statement laid out as on paper: rows with an inner (items) and an outer
/// (totals) money column. Built once here and drawn by both the statements
/// page and the PDF export, so the two always match.
class StatementSheet {
  const StatementSheet({required this.title, required this.period, required this.rows});

  final String title;
  final String period;
  final List<SheetRow> rows;
}

sealed class SheetRow {
  const SheetRow();
}

class SheetHeading extends SheetRow {
  const SheetHeading(this.text);
  final String text;
}

class SheetLine extends SheetRow {
  const SheetLine(
    this.label, {
    this.inner,
    this.outer,
    this.indent = 0,
    this.bold = false,
    this.topRule = false,
    this.doubleRule = false,
  });

  final String label;

  /// Sen; negative prints in brackets.
  final int? inner;
  final int? outer;
  final int indent;
  final bool bold;

  /// A rule above the outer figure: a subtotal.
  final bool topRule;

  /// Double rule under the outer figure: a final total.
  final bool doubleRule;
}

class SheetGap extends SheetRow {
  const SheetGap();
}

/// A ✓/✗ check line under a statement.
class SheetCheck extends SheetRow {
  const SheetCheck({required this.ok, required this.text});
  final bool ok;
  final String text;
}

/// The study-guide statement formats.
class StatementSheets {
  const StatementSheets(this.l10n, this.locale);

  final AppLocalizations l10n;
  final String locale;

  StatementSheet profitOrLoss(FinancialStatements s) {
    final net = s.netIncome;
    return StatementSheet(
      title: l10n.incomeStatementTitle,
      period: l10n.forPeriodEnded(s.asOf),
      rows: [
        // Revenue / Sales, less returns and discounts → Net revenue
        for (final l in s.sales) SheetLine(l.name, inner: l.amount),
        for (final l in s.salesDeductions) SheetLine(l10n.lessItem(l.name), inner: l.amount, indent: 1),
        SheetLine(l10n.netRevenue, outer: s.netRevenue, topRule: s.sales.isNotEmpty),
        // Less: Cost of sales → Gross profit
        if (s.costOfSales.length == 1)
          SheetLine(l10n.lessCostOfSales, outer: -s.totalCostOfSales)
        else if (s.costOfSales.length > 1) ...[
          SheetHeading(l10n.lessCostOfSales),
          for (final l in s.costOfSales) SheetLine(l.name, inner: l.amount, indent: 1),
          SheetLine('', outer: -s.totalCostOfSales, topRule: true),
        ],
        SheetLine(s.grossProfit >= 0 ? l10n.grossProfit : l10n.grossLoss,
            outer: s.grossProfit, bold: true, topRule: true),
        // Other income
        if (s.otherIncome.isNotEmpty) ...[
          const SheetGap(),
          SheetHeading(l10n.addOtherIncome),
          for (final l in s.otherIncome) SheetLine(l.name, inner: l.amount, indent: 1),
          SheetLine(l10n.totalOtherIncome, outer: s.totalOtherIncome, topRule: true),
        ],
        // Less: Expenses
        if (s.expenses.isNotEmpty) ...[
          const SheetGap(),
          SheetHeading(l10n.lessExpenses),
          for (final l in s.expenses) SheetLine(l.name, inner: l.amount, indent: 1),
          SheetLine(l10n.totalExpenses, outer: -s.totalExpenses, topRule: true),
        ],
        const SheetGap(),
        SheetLine(net >= 0 ? l10n.profitForPeriod : l10n.lossForPeriod,
            outer: net, bold: true, topRule: true, doubleRule: true),
      ],
    );
  }

  StatementSheet changesInEquity(FinancialStatements s) {
    final net = s.netIncome;
    return StatementSheet(
      title: l10n.changesInEquityTitle,
      period: l10n.forPeriodEnded(s.asOf),
      rows: [
        SheetLine(l10n.openingCapital, outer: s.openingCapital),
        if (s.capitalIntroduced != 0) SheetLine(l10n.capitalIntroduced, outer: s.capitalIntroduced),
        SheetLine(net >= 0 ? l10n.addNetProfit : l10n.lessNetLoss, outer: net),
        if (s.drawings != 0) SheetLine(l10n.lessDrawings, outer: -s.drawings),
        SheetLine(l10n.closingCapital, outer: s.closingCapital, bold: true, topRule: true, doubleRule: true),
      ],
    );
  }

  StatementSheet financialPosition(FinancialStatements s) {
    final net = s.netIncome;
    List<SheetRow> section(String heading, List<StatementLine> lines, String totalLabel, int total) => [
          SheetHeading(heading),
          for (final l in lines) SheetLine(l.name, inner: l.amount, indent: 1),
          SheetLine(totalLabel, outer: total, topRule: true),
        ];
    return StatementSheet(
      title: l10n.financialPositionTitle,
      period: l10n.asAtDate(s.asOf),
      rows: [
        SheetHeading(l10n.assetsHeading),
        if (s.nonCurrentAssets.isNotEmpty)
          ...section(l10n.nonCurrentAssets, s.nonCurrentAssets, l10n.totalNonCurrentAssets, s.totalNonCurrentAssets),
        ...section(l10n.currentAssets, s.currentAssets, l10n.totalCurrentAssets, s.totalCurrentAssets),
        SheetLine(l10n.totalAssets, outer: s.totalAssets, bold: true, topRule: true, doubleRule: true),
        const SheetGap(),
        SheetHeading(l10n.equityAndLiabilitiesHeading),
        SheetHeading(l10n.equityHeading),
        SheetLine(l10n.capitalLine, inner: s.capitalBeforeProfit, indent: 1),
        SheetLine(net >= 0 ? l10n.addNetProfit : l10n.lessNetLoss, inner: net, indent: 1),
        if (s.drawings != 0) SheetLine(l10n.lessDrawings, inner: -s.drawings, indent: 1),
        SheetLine(l10n.closingEquity, outer: s.closingCapital, topRule: true),
        if (s.nonCurrentLiabilities.isNotEmpty)
          ...section(l10n.nonCurrentLiabilities, s.nonCurrentLiabilities, l10n.totalNonCurrentLiabilities,
              s.totalNonCurrentLiabilities),
        if (s.currentLiabilities.isNotEmpty)
          ...section(l10n.currentLiabilities, s.currentLiabilities, l10n.totalCurrentLiabilities,
              s.totalCurrentLiabilities),
        const SheetGap(),
        SheetLine(l10n.totalLiabilitiesEquity,
            outer: s.totalLiabilitiesAndEquity, bold: true, topRule: true, doubleRule: true),
        SheetCheck(
          ok: s.balances,
          text: s.balances
              ? l10n.statementBalances
              : l10n.statementUnbalanced(Money.format((s.totalAssets - s.totalLiabilitiesAndEquity).abs(), locale)),
        ),
      ],
    );
  }

  StatementSheet cashFlows(CashFlowStatement c) {
    List<SheetRow> accounts(List<CashFlowLine> lines) =>
        [for (final l in lines) SheetLine(l.name, inner: l.amount, indent: 1)];
    final diff = c.closingCash - (c.openingCash + c.netChange);
    return StatementSheet(
      title: l10n.cashFlowTitle,
      period: l10n.forPeriodEnded(c.to),
      rows: [
        SheetHeading(l10n.cfOperating),
        SheetLine(l10n.cfCustomers, inner: c.receivedFromCustomers, indent: 1),
        SheetLine(l10n.cfSuppliers, inner: c.paidToSuppliersAndEmployees, indent: 1),
        if (c.otherOperating != 0) SheetLine(l10n.cfOtherOperating, inner: c.otherOperating, indent: 1),
        SheetLine(l10n.cfNetOperating, outer: c.netOperating, topRule: true),
        const SheetGap(),
        SheetHeading(l10n.cfInvesting),
        ...accounts(c.investingLines),
        SheetLine(l10n.cfNetInvesting, outer: c.netInvesting, topRule: c.investingLines.isNotEmpty),
        const SheetGap(),
        SheetHeading(l10n.cfFinancing),
        ...accounts(c.financingLines),
        SheetLine(l10n.cfNetFinancing, outer: c.netFinancing, topRule: c.financingLines.isNotEmpty),
        const SheetGap(),
        SheetLine(l10n.cfNetChange, outer: c.netChange, bold: true, topRule: true),
        SheetLine(l10n.cfOpening, outer: c.openingCash),
        SheetLine(l10n.cfClosing, outer: c.closingCash, bold: true, topRule: true, doubleRule: true),
        SheetCheck(
          ok: c.reconciles,
          text: c.reconciles ? l10n.cfReconciles : l10n.cfNotReconciled(Money.format(diff.abs(), locale)),
        ),
      ],
    );
  }
}
