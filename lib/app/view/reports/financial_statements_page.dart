import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/report/period_report_view_model.dart';
import '../base_stateful_page.dart';
import 'widgets/report_widgets.dart';
import 'widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';
import '../../utils/statement_sheets.dart';

/// Statement of profit or loss, changes in equity, financial position and
/// cash flows, one tab each, laid out as in the study guide.
class FinancialStatementsPage extends BaseStatefulPage {
  const FinancialStatementsPage({this.initialTab = 0, super.key});

  /// 0 profit or loss, 1 changes in equity, 2 financial position, 3 cash flows.
  final int initialTab;

  static Future<void> open(BuildContext context, {int initialTab = 0}) async {
    final company = context.read<CompanyViewModel>().state.company;
    if (company == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => PeriodReportViewModel(
            companyId: company.id,
            fiscalYearStartMonth: company.fiscalYearStartMonth,
          ),
          child: FinancialStatementsPage(initialTab: initialTab),
        ),
      ),
    );
  }

  @override
  State<FinancialStatementsPage> createState() => _FinancialStatementsPageState();
}

class _FinancialStatementsPageState extends BaseStatefulState<FinancialStatementsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PeriodReportViewModel>().start();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() {
    final l10n = context.l10n;
    return AppBar(
      title: Text(l10n.statementsTitle),
      actions: [
        Consumer<PeriodReportViewModel>(
          builder: (context, vm, _) {
            final s = vm.state.statements;
            final c = vm.state.cashFlow;
            return ExportPdfButton(
              fileName: pdfFileName(l10n.statementsTitle, vm.state.asOf),
              build: s == null || c == null || vm.state.isLoading
                  ? null
                  : (pdf) => pdf.financialStatements(s, cashFlow: c),
            );
          },
        ),
      ],
      bottom: TabBar(
        controller: _tabs,
        isScrollable: true,
        indicatorColor: CustomColors.baseSurface,
        labelColor: CustomColors.baseSurface,
        unselectedLabelColor: CustomColors.surfacePrimaryDefault,
        tabs: [
          Tab(text: l10n.incomeStatementTitle),
          Tab(text: l10n.changesInEquityTitle),
          Tab(text: l10n.financialPositionTitle),
          Tab(text: l10n.cashFlowTitle),
        ],
      ),
    );
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<PeriodReportViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<PeriodReportViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<PeriodReportViewModel>().consumed();
    });

    final isLoading = context.select<PeriodReportViewModel, bool>((vm) => vm.state.isLoading);

    return Stack(
      children: [
        Consumer<PeriodReportViewModel>(
          builder: (context, vm, _) {
            final state = vm.state;
            final statements = state.statements;
            final cashFlow = state.cashFlow;
            final sheets = StatementSheets(context.l10n, Localizations.localeOf(context).toLanguageTag());
            Widget page(StatementSheet? sheet) => RefreshIndicator(
                  onRefresh: vm.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.all(AppSizer.sp16),
                    children: [
                      ResponsiveCenter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Card(
                              child: Padding(
                                padding: EdgeInsets.all(AppSizer.sp16),
                                child: FiscalPeriodSelector(
                                  years: state.years,
                                  year: state.year,
                                  onYear: vm.selectYear,
                                  asOf: state.asOf,
                                  onAsOf: vm.setAsOf,
                                ),
                              ),
                            ),
                            SizedBox(height: AppSizer.sp16),
                            if (sheet != null) _sheet(sheet),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
            return TabBarView(
              controller: _tabs,
              children: [
                page(statements == null ? null : sheets.profitOrLoss(statements)),
                page(statements == null ? null : sheets.changesInEquity(statements)),
                page(statements == null ? null : sheets.financialPosition(statements)),
                page(cashFlow == null ? null : sheets.cashFlows(cashFlow)),
              ],
            );
          },
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  /// Paper-style statement: company, title, period, then the rows.
  Widget _sheet(StatementSheet sheet) {
    final textTheme = Theme.of(context).textTheme;
    final company = context.read<CompanyViewModel>().state.company?.name ?? '';
    return Card(
      child: Padding(
        padding: EdgeInsets.all(AppSizer.sp20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(company, textAlign: TextAlign.center, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            Text(sheet.title, textAlign: TextAlign.center, style: textTheme.labelLarge),
            Text(
              sheet.period,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
            ),
            SizedBox(height: AppSizer.sp8),
            Align(
              alignment: Alignment.centerRight,
              child: Text('RM', style: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            const Divider(),
            for (final row in sheet.rows) _row(row),
          ],
        ),
      ),
    );
  }

  Widget _row(SheetRow row) => switch (row) {
        SheetHeading(:final text) => Padding(
            padding: EdgeInsets.only(top: AppSizer.sp12, bottom: AppSizer.sp4),
            child: Text(text, style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
        SheetLine l => StatementRow(
            label: l.label,
            inner: l.inner,
            outer: l.outer,
            indent: l.indent,
            bold: l.bold,
            topRule: l.topRule,
            doubleRule: l.doubleRule,
          ),
        SheetGap() => SizedBox(height: AppSizer.sp8),
        SheetCheck(:final ok, :final text) => Padding(
            padding: EdgeInsets.only(top: AppSizer.sp12),
            child: BalanceCheck(ok: ok, okText: text, failText: text),
          ),
      };
}
