import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/report/statement_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/report/period_report_view_model.dart';
import '../base_stateful_page.dart';
import 'widgets/report_widgets.dart';
import 'widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';

/// The 10-column worksheet. Scrolls sideways on narrow screens.
class WorksheetPage extends BaseStatefulPage {
  const WorksheetPage({super.key});

  static Future<void> open(BuildContext context) async {
    final company = context.read<CompanyViewModel>().state.company;
    if (company == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => PeriodReportViewModel(
            companyId: company.id,
            fiscalYearStartMonth: company.fiscalYearStartMonth,
          ),
          child: const WorksheetPage(),
        ),
      ),
    );
  }

  @override
  State<WorksheetPage> createState() => _WorksheetPageState();
}

class _WorksheetPageState extends BaseStatefulState<WorksheetPage> {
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
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.worksheetTitle),
        actions: [
          Consumer<PeriodReportViewModel>(
            builder: (context, vm, _) {
              final ws = vm.state.worksheet;
              return ExportPdfButton(
                fileName: pdfFileName(context.l10n.worksheetTitle, vm.state.asOf),
                build: ws == null || vm.state.isLoading ? null : (pdf) => pdf.worksheet(ws),
              );
            },
          ),
        ],
      );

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
            final worksheet = state.worksheet;
            return RefreshIndicator(
              onRefresh: vm.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(AppSizer.sp16),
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
                  if (worksheet != null) _worksheet(worksheet),
                ],
              ),
            );
          },
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Widget _worksheet(WorksheetModel ws) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final accountW = AppSizer.sp200;
    final cellW = AppSizer.sp96;
    final groupW = cellW * 2;

    String cell(int v) => v == 0 ? '' : Money.format(v, locale);
    Widget pair((int, int) v, {bool bold = false}) => Row(children: [
          AmountCell(cell(v.$1), width: cellW, bold: bold),
          AmountCell(cell(v.$2), width: cellW, bold: bold),
        ]);
    Widget divider() => Container(width: AppSizer.sp1, height: AppSizer.sp20, color: CustomColors.dividerColor);
    Widget row(Widget label, List<(int, int)> pairs, {bool bold = false, Color? background}) => Container(
          color: background,
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp6),
          child: Row(children: [
            SizedBox(width: accountW, child: label),
            for (final p in pairs) ...[divider(), pair(p, bold: bold)],
          ]),
        );

    final groups = [
      l10n.wsTrialBalance,
      l10n.wsAdjustments,
      l10n.wsAdjustedTrialBalance,
      l10n.wsIncomeStatement,
      l10n.wsBalanceSheet,
    ];
    final net = ws.netIncome;
    final isTotal = ws.incomeStatementTotal;
    final bsTotal = ws.balanceSheetTotal;
    // Net profit goes on the debit side of the income statement columns and
    // the credit side of the balance sheet columns (a loss the other way).
    final netIs = net >= 0 ? (net, 0) : (0, -net);
    final netBs = net >= 0 ? (0, net) : (-net, 0);

    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Group headings
        Row(children: [
          SizedBox(width: accountW),
          for (final g in groups) ...[
            divider(),
            SizedBox(
              width: groupW,
              child: Text(g, textAlign: TextAlign.center, style: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ],
        ]),
        Row(children: [
          SizedBox(width: accountW, child: ColumnHeading(l10n.accountNameLabel, alignEnd: false)),
          for (var i = 0; i < groups.length; i++) ...[
            divider(),
            ColumnHeading(l10n.drShort, width: cellW),
            ColumnHeading(l10n.crShort, width: cellW),
          ],
        ]),
        const Divider(),
        for (final r in ws.rows)
          row(
            Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: '${r.code}  ',
                  style: TextStyle(fontFamily: FontFamily.robotoMono.family, color: CustomColors.textSecondary),
                ),
                TextSpan(text: r.name),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium,
            ),
            [r.trialBalance, r.adjustments, r.adjustedTrialBalance, r.incomeStatement, r.balanceSheet],
            background: r.adjustment != 0 ? CustomColors.surfaceWarningSubdued : null,
          ),
        const Divider(),
        row(
          Text(l10n.totalLabel, style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
          [ws.trialBalanceTotal, ws.adjustmentsTotal, ws.adjustedTotal, isTotal, bsTotal],
          bold: true,
        ),
        row(
          Text(net >= 0 ? l10n.netProfit : l10n.netLoss, style: textTheme.labelMedium),
          [(0, 0), (0, 0), (0, 0), netIs, netBs],
        ),
        row(
          const SizedBox.shrink(),
          [
            (0, 0),
            (0, 0),
            (0, 0),
            (isTotal.$1 + netIs.$1, isTotal.$2 + netIs.$2),
            (bsTotal.$1 + netBs.$1, bsTotal.$2 + netBs.$2),
          ],
          bold: true,
        ),
      ],
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(AppSizer.sp16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.asAtDate(ws.asOf), style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
            SizedBox(height: AppSizer.sp12),
            if (ws.rows.isEmpty)
              Text(l10n.worksheetEmpty, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary))
            else
              SingleChildScrollView(scrollDirection: Axis.horizontal, child: table),
            SizedBox(height: AppSizer.sp12),
            BalanceCheck(ok: ws.balances, okText: l10n.worksheetBalances, failText: l10n.worksheetUnbalanced),
          ],
        ),
      ),
    );
  }
}
