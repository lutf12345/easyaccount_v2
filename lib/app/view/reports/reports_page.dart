import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../base_stateful_page.dart';
import 'package:provider/provider.dart';

import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/expense/expenses_view_model.dart';
import '../expense/spend_page.dart';
import '../sales/sales_report_page.dart';
import '../home/hub_list.dart';
import 'financial_statements_page.dart';
import 'ledger_page.dart';
import 'trial_balance_page.dart';
import 'worksheet_page.dart';
import 'year_end_closing_page.dart';

/// Every report: plain shop reports first, then the accountant's ones in
/// accounting-cycle order.
class ReportsPage extends BaseStatefulPage {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends BaseStatefulState<ReportsPage> {
  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.reportsTitle));

  void _spending() {
    final companyId = context.read<CompanyViewModel>().state.company?.id ?? '';
    Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => ExpensesViewModel(companyId: companyId),
        child: const SpendView(reportOnly: true),
      ),
    ));
  }

  @override
  Widget body() {
    final l10n = context.l10n;
    void statements(int tab) => FinancialStatementsPage.open(context, initialTab: tab);
    return HubList(sections: [
      (l10n.reportsShopSection, [
        (icon: Icons.trending_up, title: l10n.incomeStatementTitle, subtitle: l10n.reportPlSubtitle, onTap: () => statements(0)),
        (icon: Icons.account_balance_outlined, title: l10n.financialPositionTitle, subtitle: l10n.reportFpSubtitle,
            onTap: () => statements(2)),
        (icon: Icons.swap_vert, title: l10n.cashFlowTitle, subtitle: l10n.reportCfSubtitle, onTap: () => statements(3)),
        (icon: Icons.bar_chart, title: l10n.salesReportTitle, subtitle: l10n.salesReportSubtitle,
            onTap: () => SalesReportPage.open(context)),
        (icon: Icons.donut_small_outlined, title: l10n.spendingReportTitle, subtitle: l10n.spendingReportSubtitle,
            onTap: _spending),
        (icon: Icons.person_outline, title: l10n.changesInEquityTitle, subtitle: l10n.reportEquitySubtitle,
            onTap: () => statements(1)),
      ]),
      (l10n.reportsAccountantSection, [
        (icon: Icons.menu_book_outlined, title: l10n.ledgerTitle, subtitle: l10n.ledgerSubtitle,
            onTap: () => LedgerPage.open(context)),
        (icon: Icons.balance_outlined, title: l10n.trialBalanceTitle, subtitle: l10n.trialBalanceSubtitle,
            onTap: () => TrialBalancePage.open(context)),
        (icon: Icons.grid_on_outlined, title: l10n.worksheetTitle, subtitle: l10n.worksheetSubtitle,
            onTap: () => WorksheetPage.open(context)),
        (icon: Icons.lock_clock_outlined, title: l10n.closingTitle, subtitle: l10n.closingSubtitle,
            onTap: () => YearEndClosingPage.open(context)),
      ]),
    ]);
  }
}
