import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/report/trial_balance_view_model.dart';
import '../../viewmodel/report/year_end_closing_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/form_fields.dart';
import 'trial_balance_page.dart';
import 'widgets/report_widgets.dart';
import '../widgets/alert_dialog.dart';

/// Preview and post the year-end closing entries, then lock the year.
class YearEndClosingPage extends BaseStatefulPage {
  const YearEndClosingPage({super.key});

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => YearEndClosingViewModel(companyId: companyId),
          child: const YearEndClosingPage(),
        ),
      ),
    );
  }

  @override
  State<YearEndClosingPage> createState() => _YearEndClosingPageState();
}

class _YearEndClosingPageState extends BaseStatefulState<YearEndClosingPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<YearEndClosingViewModel>().start();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.closingTitle));

  Future<void> _close() async {
    final vm = context.read<YearEndClosingViewModel>();
    final year = vm.state.year;
    if (year == null) return;
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        title: l10n.closeYearConfirmTitle,
        description: l10n.closeYearConfirmMessage(year.start, year.end),
        confirmButtonText: l10n.actionCloseYear,
        confirmButtonTheme: ExpandedButtonTheme.error,
      ),
    );
    if (ok != true || !mounted) return;
    if (await vm.close() && mounted) showSnackBarMessage(l10n.yearClosed);
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<YearEndClosingViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<YearEndClosingViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<YearEndClosingViewModel>().consumed();
    });

    final isLoading = context.select<YearEndClosingViewModel, bool>((vm) => vm.state.isLoading);
    final canEdit = context.select<CompanyViewModel, bool>((c) => c.state.canEditBooks);

    return Stack(
      children: [
        Consumer<YearEndClosingViewModel>(
          builder: (context, vm, _) => ListView(
            padding: EdgeInsets.all(AppSizer.sp16),
            children: [ResponsiveCenter(child: _content(vm, canEdit: canEdit))],
          ),
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Widget _content(YearEndClosingViewModel vm, {required bool canEdit}) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final state = vm.state;
    final year = state.year;
    final preview = state.preview;
    final lastClosed = state.lastClosed;
    final gap = SizedBox(height: AppSizer.sp16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lastClosed != null) ...[
          Card(
            color: CustomColors.surfaceSuccessSubdued,
            child: Padding(
              padding: EdgeInsets.all(AppSizer.sp16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.check_circle, color: CustomColors.iconSuccess, size: AppSizer.sp20),
                    SizedBox(width: AppSizer.sp8),
                    Expanded(
                      child: Text(
                        '${l10n.yearClosed}: ${l10n.fiscalYearRange(lastClosed.start, lastClosed.end)}',
                        style: textTheme.labelLarge,
                      ),
                    ),
                  ]),
                  SizedBox(height: AppSizer.sp8),
                  OutlinedButton(
                    onPressed: () => TrialBalancePage.open(
                      context,
                      asOf: lastClosed.end,
                      mode: TrialBalanceMode.postClosing,
                    ),
                    child: Text(l10n.actionViewPostClosingTb),
                  ),
                ],
              ),
            ),
          ),
          gap,
        ],
        // Closed years, for reference.
        for (final y in state.years.where((y) => y.isClosed))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.lock_outline, color: CustomColors.iconDefault, size: AppSizer.sp20),
            title: Text(l10n.fiscalYearRange(y.start, y.end), style: textTheme.labelMedium),
            subtitle: y.closedAt == null
                ? null
                : Text(l10n.yearClosedOn(y.closedAt!),
                    style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary)),
          ),
        if (year == null) ...[
          if (!state.isLoading)
            Padding(
              padding: EdgeInsets.all(AppSizer.sp24),
              child: Text(
                l10n.closingNoOpenYear,
                textAlign: TextAlign.center,
                style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
              ),
            ),
        ] else ...[
          Card(
            child: Padding(
              padding: EdgeInsets.all(AppSizer.sp16),
              child: Column(
                children: [
                  FiscalPeriodSelector(years: state.openYears, year: year, onYear: vm.selectYear),
                  SizedBox(height: AppSizer.sp12),
                  _accountDropdown(
                    label: l10n.closingCapitalAccount,
                    accounts: state.equityAccounts,
                    value: state.capitalAccountId,
                    onChanged: vm.setCapitalAccount,
                  ),
                  SizedBox(height: AppSizer.sp12),
                  _accountDropdown(
                    label: l10n.closingIncomeSummaryAccount,
                    accounts: state.equityAccounts,
                    value: state.incomeSummaryAccountId,
                    onChanged: vm.setIncomeSummaryAccount,
                  ),
                ],
              ),
            ),
          ),
          gap,
          if (preview != null)
            Card(
              child: Padding(
                padding: EdgeInsets.all(AppSizer.sp16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.closingStepsTitle(year.end), style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    SizedBox(height: AppSizer.sp8),
                    StatementRow(label: '1. ${l10n.closingStep1}', outer: preview.totalRevenue),
                    StatementRow(label: '2. ${l10n.closingStep2}', outer: -preview.totalCostsAndExpenses),
                    StatementRow(
                      label: '3. ${l10n.closingStep3}',
                      outer: preview.netIncome,
                      topRule: true,
                    ),
                    StatementRow(label: '4. ${l10n.closingStep4}', outer: -preview.drawings),
                    const Divider(),
                    StatementRow(label: l10n.openingCapital, outer: preview.openingCapital + preview.capitalIntroduced),
                    StatementRow(
                      label: l10n.capitalAfterClosing,
                      outer: preview.closingCapital,
                      bold: true,
                      topRule: true,
                      doubleRule: true,
                    ),
                  ],
                ),
              ),
            ),
          gap,
          if (canEdit)
            PrimaryButton(
              label: l10n.actionCloseYear,
              isBusy: state.isClosing,
              onPressed: state.canClose ? _close : null,
            )
          else
            Text(l10n.viewOnlyNotice, textAlign: TextAlign.center, style: textTheme.labelMedium),
        ],
      ],
    );
  }

  Widget _accountDropdown({
    required String label,
    required List<AccountModel> accounts,
    required String? value,
    required ValueChanged<String> onChanged,
  }) =>
      LabeledField(
        label,
        isRequired: true,
        marginBottom: 0,
        child: DropdownButtonFormField<String>(
          key: ValueKey('$label-$value-${accounts.length}'),
          initialValue: accounts.any((a) => a.id == value) ? value : null,
          isExpanded: true,
          style: appFieldTextStyle(context),
          decoration: appInputDecoration(),
          items: [
            for (final a in accounts)
              DropdownMenuItem(value: a.id, child: Text('${a.code}  ${a.name}', overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (id) {
            if (id != null) onChanged(id);
          },
        ),
      );
}
