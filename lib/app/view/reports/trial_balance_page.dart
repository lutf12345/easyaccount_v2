import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/report/report_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/report/trial_balance_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/form_fields.dart';
import 'ledger_page.dart';
import 'widgets/report_widgets.dart';
import 'widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';
import '../widgets/app_choice_chip.dart';

/// Trial balance as at a date: every account's balance in the Debit or
/// Credit column, with totals that must agree. Tap a row for its ledger.
class TrialBalancePage extends BaseStatefulPage {
  const TrialBalancePage({super.key});

  static Future<void> open(
    BuildContext context, {
    DateTime? asOf,
    TrialBalanceMode mode = TrialBalanceMode.adjusted,
  }) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => TrialBalanceViewModel(
              companyId: companyId, asOf: asOf, mode: mode),
          child: const TrialBalancePage(),
        ),
      ),
    );
  }

  @override
  State<TrialBalancePage> createState() => _TrialBalancePageState();
}

class _TrialBalancePageState extends BaseStatefulState<TrialBalancePage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TrialBalanceViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.trialBalanceTitle),
        actions: [
          Consumer<TrialBalanceViewModel>(
            builder: (context, vm, _) {
              final model = vm.state.model;
              return ExportPdfButton(
                fileName:
                    pdfFileName(context.l10n.trialBalanceTitle, vm.state.asOf),
                build: model == null || vm.state.isLoading
                    ? null
                    : (pdf) => pdf.trialBalance(model,
                        modeLabel: _modeLabel(vm.state.mode),
                        hideZero: vm.state.hideZero),
              );
            },
          ),
        ],
      );

  @override
  Widget body() {
    _urgentErrorObservable = context
        .select<TrialBalanceViewModel, ErrorModel>((vm) => vm.urgentError);
    final response =
        context.select<TrialBalanceViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<TrialBalanceViewModel>().consumed();
    });

    final isLoading =
        context.select<TrialBalanceViewModel, bool>((vm) => vm.state.isLoading);

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () => context.read<TrialBalanceViewModel>().load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(AppSizer.sp16),
            children: [
              ResponsiveCenter(
                maxWidth: 820,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _filters(),
                    SizedBox(height: AppSizer.sp16),
                    _table(),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Widget _filters() => Consumer<TrialBalanceViewModel>(
        builder: (context, vm, _) {
          final l10n = context.l10n;
          final state = vm.state;
          return Card(
            child: Padding(
              padding: EdgeInsets.all(AppSizer.sp16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DateField(
                      label: l10n.asOfDateLabel,
                      value: state.asOf,
                      onChanged: vm.setAsOf),
                  SizedBox(height: AppSizer.sp12),
                  Wrap(
                    spacing: AppSizer.sp8,
                    runSpacing: AppSizer.sp4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final mode in TrialBalanceMode.values)
                        AppChoiceChip(
                          label: Text(_modeLabel(mode)),
                          selected: state.mode == mode,
                          onSelected: (_) => vm.setMode(mode),
                        ),
                      FilterChip(
                        label: Text(
                          l10n.hideZeroBalancesLabel,
                          style: chipLabelStyle(context,
                              selected: state.hideZero),
                        ),
                        selected: state.hideZero,
                        selectedColor: CustomColors.surfacePrimaryDefault,
                        onSelected: vm.setHideZero,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _table() => Consumer<TrialBalanceViewModel>(
        builder: (context, vm, _) {
          final l10n = context.l10n;
          final textTheme = Theme.of(context).textTheme;
          final state = vm.state;
          final model = state.model;
          if (model == null) return const SizedBox.shrink();

          final locale = Localizations.localeOf(context).toLanguageTag();
          final rows = state.visibleRows;
          final compact = WindowSize.of(context).isCompact;
          final amountW = compact ? AppSizer.sp90 : AppSizer.sp120;
          final codeW = AppSizer.sp56;

          return Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: AppSizer.sp12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Heading: company-style title block.
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16),
                    child: Text(
                      '${_modeLabel(state.mode)} · '
                      '${l10n.asAtDate(model.asOf)}',
                      style: textTheme.labelMedium
                          ?.copyWith(color: CustomColors.textSecondary),
                    ),
                  ),
                  SizedBox(height: AppSizer.sp8),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16),
                    child: Row(children: [
                      ColumnHeading(l10n.accountCodeLabel,
                          width: codeW, alignEnd: false),
                      Expanded(
                          child: ColumnHeading(l10n.accountNameLabel,
                              alignEnd: false)),
                      ColumnHeading(l10n.balanceDebit, width: amountW),
                      ColumnHeading(l10n.balanceCredit, width: amountW),
                    ]),
                  ),
                  const Divider(),
                  if (rows.isEmpty)
                    Padding(
                      padding: EdgeInsets.all(AppSizer.sp16),
                      child: Text(
                        l10n.trialBalanceEmpty,
                        textAlign: TextAlign.center,
                        style: textTheme.labelMedium
                            ?.copyWith(color: CustomColors.textSecondary),
                      ),
                    ),
                  for (final row in rows) _row(row, locale, codeW, amountW),
                  const Divider(),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16),
                    child: Row(children: [
                      SizedBox(width: codeW),
                      Expanded(
                        child: Text(l10n.totalLabel,
                            style: textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                      ),
                      AmountCell(Money.format(model.totalDebit, locale),
                          width: amountW, bold: true),
                      AmountCell(Money.format(model.totalCredit, locale),
                          width: amountW, bold: true),
                    ]),
                  ),
                  SizedBox(height: AppSizer.sp12),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16),
                    child: BalanceCheck(
                      ok: model.isBalanced,
                      okText: l10n.trialBalanceAgrees,
                      failText: l10n.trialBalanceDisagrees(
                        Money.format(
                            (model.totalDebit - model.totalCredit).abs(),
                            locale),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _row(
      TrialBalanceRow row, String locale, double codeW, double amountW) {
    final textTheme = Theme.of(context).textTheme;
    final asOf = context.read<TrialBalanceViewModel>().state.asOf;
    return InkWell(
      onTap: () => LedgerPage.open(context, accountId: row.accountId, to: asOf),
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: AppSizer.sp16, vertical: AppSizer.sp8),
        child: Row(
          children: [
            SizedBox(
              width: codeW,
              child: Text(
                row.code,
                style: textTheme.labelMedium?.copyWith(
                  fontFamily: FontFamily.robotoMono.family,
                  color: CustomColors.textPrimary,
                ),
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Flexible(child: Text(row.name, style: textTheme.labelMedium)),
                  if (row.isAbnormal) ...[
                    SizedBox(width: AppSizer.sp4),
                    Tooltip(
                      message: context.l10n.abnormalBalanceHint,
                      child: Icon(Icons.warning_amber_rounded,
                          size: AppSizer.sp16, color: CustomColors.iconWarning),
                    ),
                  ],
                ],
              ),
            ),
            AmountCell(
                row.debitColumn > 0
                    ? Money.format(row.debitColumn, locale)
                    : '',
                width: amountW),
            AmountCell(
                row.creditColumn > 0
                    ? Money.format(row.creditColumn, locale)
                    : '',
                width: amountW),
          ],
        ),
      ),
    );
  }

  String _modeLabel(TrialBalanceMode mode) => switch (mode) {
        TrialBalanceMode.unadjusted => context.l10n.unadjustedLabel,
        TrialBalanceMode.adjusted => context.l10n.adjustedLabel,
        TrialBalanceMode.postClosing => context.l10n.postClosingLabel,
      };
}
