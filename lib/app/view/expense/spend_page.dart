import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/expense/expense_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/expense/expenses_view_model.dart';
import '../base_stateful_page.dart';
import '../reports/widgets/report_widgets.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/with_controllers.dart';
import 'expense_form_page.dart';
import 'widgets/expense_labels.dart';
import 'widgets/spend_widgets.dart';
import 'package:intl/intl.dart';
import '../reports/widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/alert_dialog.dart';

/// The Spend tab: this month's spending by category, bills not paid yet,
/// and every expense, with a button to record one.
class SpendPage extends StatelessWidget {
  const SpendPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => ExpensesViewModel(companyId: context.read<CompanyViewModel>().state.company?.id ?? ''),
        child: const SpendView(),
      );
}

/// Reads [ExpensesViewModel] from above. [reportOnly] shows just the month
/// and its breakdown (the spending report).
class SpendView extends BaseStatefulPage {
  const SpendView({this.reportOnly = false, super.key});

  final bool reportOnly;

  @override
  State<SpendView> createState() => _SpendViewState();
}

class _SpendViewState extends BaseStatefulState<SpendView> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ExpensesViewModel>().start();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(widget.reportOnly ? context.l10n.spendingReportTitle : context.l10n.spendTitle),
        actions: [
          if (widget.reportOnly)
            Consumer<ExpensesViewModel>(builder: (context, vm, _) {
              final state = vm.state;
              final period = DateFormat.yMMMM(Localizations.localeOf(context).toLanguageTag()).format(state.month);
              return ExportPdfButton(
                fileName: pdfFileName(context.l10n.spendingReportTitle, state.month),
                build: state.isLoading
                    ? null
                    : (pdf) => pdf.spendingReport(
                          [for (final r in state.byCategory) (r.category.label(context), r.amount, r.count)],
                          period: period,
                          total: state.monthTotal,
                        ),
              );
            }),
        ],
      );

  bool get _canEdit => context.read<CompanyViewModel>().state.can(Permission.expenses);

  @override
  Widget? floatingActionButton() => widget.reportOnly || !_canEdit
      ? null
      : FloatingActionButton.extended(
          heroTag: 'spend-fab',
          backgroundColor: CustomColors.actionPrimaryDefault,
          onPressed: _record,
          icon: const Icon(Icons.add),
          label: Text(context.l10n.actionRecordExpense),
        );

  Future<void> _record() async {
    final saved = await ExpenseFormPage.open(context);
    if (saved == true && mounted) await context.read<ExpensesViewModel>().load();
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<ExpensesViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<ExpensesViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<ExpensesViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<ExpensesViewModel>();
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;

    Widget section(String title, List<Widget> tiles, {String? trailing}) => Padding(
          padding: EdgeInsets.only(top: AppSizer.sp20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(left: AppSizer.sp4, bottom: AppSizer.sp8),
                child: Row(children: [
                  Expanded(child: Text(title, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700))),
                  if (trailing != null)
                    Text(trailing, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                ]),
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final (i, t) in tiles.indexed) ...[if (i > 0) const Divider(height: 1), t],
                ]),
              ),
            ],
          ),
        );

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp8, AppSizer.sp16, AppSizer.sp96),
            children: [
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MonthSwitcher(month: state.month, today: vm.today, onMove: vm.moveMonth),
                    CategoryBreakdown(state: state),
                    if (!widget.reportOnly && state.unpaid.isNotEmpty)
                      section(
                        l10n.spendUnpaidTitle,
                        [
                          for (final e in state.unpaid)
                            ExpenseTile(
                              expense: e,
                              category: state.categoryOf(e),
                              onTap: () => _details(e),
                              trailing: _canEdit
                                  ? TextButton(onPressed: () => _pay(e), child: Text(l10n.actionPayNow))
                                  : null,
                            ),
                        ],
                        trailing: l10n.spendUnpaidTotal(rmText(context, state.unpaidTotal)),
                      ),
                    if (!widget.reportOnly && state.expenses.isNotEmpty)
                      section(
                        l10n.spendHistory,
                        [
                          for (final e in state.expenses)
                            ExpenseTile(expense: e, category: state.categoryOf(e), onTap: () => _details(e)),
                        ],
                        trailing: l10n.expenseCount(state.expenses.where((e) => !e.isVoided).length),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (state.isLoading || state.isSaving) buildLoadingIndicator(),
      ],
    );
  }

  /// Choose the cash/bank account and date, then pay the bill.
  Future<void> _pay(ExpenseModel e) async {
    final vm = context.read<ExpensesViewModel>();
    final l10n = context.l10n;
    final accounts = vm.state.cashAccounts;
    if (accounts.isEmpty) return;
    var accountId = accounts.first.id;
    var date = vm.today.isBefore(e.date) ? e.date : vm.today;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AppAlertDialog(
          title: l10n.payBillTitle,
          confirmButtonText: l10n.actionPayNow,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${vm.state.categoryOf(e)?.label(context) ?? ''} · ${rmText(context, e.amount)}'),
              SizedBox(height: AppSizer.sp12),
              Text(l10n.expensePaidFrom, style: Theme.of(context).textTheme.labelMedium),
              Wrap(spacing: AppSizer.sp8, children: [
                for (final a in accounts)
                  AppChoiceChip(
                    label: Text(a.name),
                    selected: a.id == accountId,
                    onSelected: (_) => setLocal(() => accountId = a.id),
                  ),
              ]),
              SizedBox(height: AppSizer.sp12),
              DateField(
                label: l10n.entryDateLabel,
                value: date,
                firstDate: e.date,
                onChanged: (d) => setLocal(() => date = d),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true && mounted) await vm.pay(e, accountId, date);
  }

  Future<void> _cancel(ExpenseModel e) async {
    final vm = context.read<ExpensesViewModel>();
    final l10n = context.l10n;
    final key = GlobalKey<FormState>();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => WithControllers(
        initial: const [''],
        builder: (dialogContext, c) => AppAlertDialog(
          title: l10n.cancelExpenseTitle,
          description: l10n.cancelExpenseMessage,
          content: Form(
            key: key,
            child: CustomTextFormField(
              l10n.reasonLabel,
              isRequired: true,
              controller: c[0],
              maxLength: 300,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v ?? '').trim().isEmpty ? l10n.validationRequired : null,
              marginBottom: 0,
            ),
          ),
          cancelButtonText: l10n.actionBack,
          confirmButtonTheme: ExpandedButtonTheme.error,
          onConfirmPressed: () {
            if (key.currentState?.validate() ?? false) Navigator.of(dialogContext).pop(c[0].text.trim());
          },
        ),
      ),
    );
    if (reason == null || !mounted) return;
    final paidOrDated = e.paidDate ?? e.date;
    await vm.voidExpense(e, reason, vm.today.isBefore(paidOrDated) ? paidOrDated : vm.today);
  }

  Future<void> _viewReceipt(ExpenseModel e) async {
    final res = await context.read<ExpensesViewModel>().receiptUrl(e);
    final url = res.data;
    if (!mounted || url == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: InteractiveViewer(
          child: Image.network(
            url,
            fit: BoxFit.contain,
            loadingBuilder: (_, child, progress) => progress == null
                ? child
                : const Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()),
            errorBuilder: (_, __, ___) =>
                const Padding(padding: EdgeInsets.all(48), child: Icon(Icons.broken_image_outlined)),
          ),
        ),
      ),
    );
  }

  /// The expense, its accounting entry, and what can be done with it.
  void _details(ExpenseModel e) {
    final state = context.read<ExpensesViewModel>().state;
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final category = state.categoryOf(e);
    final debit = state.accountOf(category?.accountId)?.name ?? '';
    final credit = e.isUnpaid || e.paidFromAccountId == null
        ? state.accounts.where((a) => a.systemKey == 'accrued').firstOrNull?.name ?? ''
        : state.accountOf(e.paidFromAccountId)?.name ?? '';
    final canEdit = _canEdit;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSizer.sp16, 0, AppSizer.sp16, AppSizer.sp16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExpenseTile(expense: e, category: category),
              if (e.note != null) Padding(padding: EdgeInsets.all(AppSizer.sp8), child: Text(e.note!)),
              if (e.paidDate case final paid? when e.status == ExpenseStatus.paid && paid != e.date)
                Padding(padding: EdgeInsets.all(AppSizer.sp8), child: Text(l10n.expensePaidOn(paid))),
              if (e.voidReason case final reason?)
                Padding(
                  padding: EdgeInsets.all(AppSizer.sp8),
                  child: Text(l10n.expenseCancelledBecause(reason),
                      style: textTheme.labelMedium?.copyWith(color: CustomColors.textCritcal)),
                ),
              // The entry it was recorded with; a later payment clears Accrued.
              AccountingEntryPanel(lines: [
                (account: debit, debit: e.amount, credit: 0),
                (account: credit, debit: 0, credit: e.amount),
              ]),
              Wrap(
                spacing: AppSizer.sp8,
                children: [
                  if (e.receiptPath != null)
                    OutlinedButton.icon(
                      onPressed: () => _viewReceipt(e),
                      icon: const Icon(Icons.receipt_outlined),
                      label: Text(l10n.actionViewReceipt),
                    ),
                  if (canEdit && e.isUnpaid)
                    FilledButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _pay(e);
                      },
                      child: Text(l10n.actionPayNow),
                    ),
                  if (canEdit && !e.isVoided)
                    TextButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _cancel(e);
                      },
                      child: Text(l10n.actionCancelExpense, style: const TextStyle(color: CustomColors.textCritcal)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
