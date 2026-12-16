import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/report/report_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/report/ledger_view_model.dart';
import '../accounts/widgets/account_labels.dart';
import '../base_stateful_page.dart';
import '../journal/widgets/account_picker_field.dart';
import 'widgets/report_widgets.dart';
import 'widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';

/// General ledger of one account: balance b/f, posted lines with a running
/// balance, balance c/d; or the same as a textbook T-account.
class LedgerPage extends BaseStatefulPage {
  const LedgerPage({super.key});

  /// Opens with its own VM, optionally for [accountId] up to [to].
  static Future<void> open(BuildContext context, {String? accountId, DateTime? to}) async {
    final company = context.read<CompanyViewModel>().state.company;
    if (company == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => LedgerViewModel(
            companyId: company.id,
            fiscalYearStartMonth: company.fiscalYearStartMonth,
            accountId: accountId,
            to: to,
          ),
          child: const LedgerPage(),
        ),
      ),
    );
  }

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends BaseStatefulState<LedgerPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LedgerViewModel>().start();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.ledgerTitle),
        actions: [
          Consumer<LedgerViewModel>(
            builder: (context, vm, _) {
              final (ledger, account) = (vm.state.ledger, vm.state.account);
              return ExportPdfButton(
                fileName: pdfFileName('${context.l10n.ledgerTitle} ${account?.code ?? ''}', vm.state.to),
                build: ledger == null || account == null || vm.state.isLoading
                    ? null
                    : (pdf) => pdf.ledger(ledger, account,
                        from: vm.state.from, to: vm.state.to, tAccount: vm.state.tAccount),
              );
            },
          ),
        ],
      );

  @override
  Widget body() {
    _urgentErrorObservable = context.select<LedgerViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<LedgerViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<LedgerViewModel>().consumed();
    });

    final isLoading = context.select<LedgerViewModel, bool>((vm) => vm.state.isLoading);

    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = WindowSize.fromWidth(constraints.maxWidth).isCompact;
            return RefreshIndicator(
              onRefresh: () => context.read<LedgerViewModel>().refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(AppSizer.sp16),
                children: [
                  ResponsiveCenter(
                    maxWidth: 1000,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _filters(compact),
                        SizedBox(height: AppSizer.sp16),
                        _ledger(compact),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Widget _filters(bool compact) => Consumer<LedgerViewModel>(
        builder: (context, vm, _) {
          final l10n = context.l10n;
          final state = vm.state;
          final picker = AccountPickerField(
            accounts: state.accounts,
            selected: state.account,
            onSelected: (a) => vm.selectAccount(a.id),
          );
          final from = DateField(
            label: l10n.fromDateLabel,
            value: state.from,
            onChanged: (d) => vm.setRange(d, state.to),
          );
          final to = DateField(
            label: l10n.toDateLabel,
            value: state.to,
            onChanged: (d) => vm.setRange(state.from, d),
          );
          final gap = SizedBox(width: AppSizer.sp12, height: AppSizer.sp12);
          return Card(
            child: Padding(
              padding: EdgeInsets.all(AppSizer.sp16),
              child: compact
                  ? Column(children: [
                      picker,
                      gap,
                      Row(children: [Expanded(child: from), gap, Expanded(child: to)]),
                    ])
                  : Row(children: [
                      Expanded(flex: 2, child: picker),
                      gap,
                      Expanded(child: from),
                      gap,
                      Expanded(child: to),
                    ]),
            ),
          );
        },
      );

  Widget _ledger(bool compact) => Consumer<LedgerViewModel>(
        builder: (context, vm, _) {
          final l10n = context.l10n;
          final textTheme = Theme.of(context).textTheme;
          final state = vm.state;
          final account = state.account;
          final ledger = state.ledger;

          if (account == null) {
            return Padding(
              padding: EdgeInsets.all(AppSizer.sp24),
              child: Text(
                l10n.ledgerChooseAccount,
                textAlign: TextAlign.center,
                style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
              ),
            );
          }
          if (ledger == null) return const SizedBox.shrink();

          final locale = Localizations.localeOf(context).toLanguageTag();
          final dateFmt = DateFormat.yMMMd(locale);
          final amountWidth = compact ? AppSizer.sp90 : AppSizer.sp110;

          return Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.all(AppSizer.sp16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Account heading, as on a ledger sheet.
                  Text(
                    '${account.code}  ${account.name}',
                    style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${account.type.label(context)} · ${l10n.normalBalanceHint(account.normalBalance.label(context))}',
                    style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                  ),
                  SizedBox(height: AppSizer.sp12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(l10n.ledgerViewRunning)),
                        ButtonSegment(value: true, label: Text(l10n.ledgerViewTAccount)),
                      ],
                      selected: {state.tAccount},
                      onSelectionChanged: (v) => vm.setTAccount(v.first),
                    ),
                  ),
                  SizedBox(height: AppSizer.sp12),
                  if (state.tAccount)
                    ..._tAccountRows(ledger, dateFmt, locale, compact, state.from, state.to)
                  else if (compact)
                    ..._compactRows(ledger, dateFmt, locale, amountWidth)
                  else
                    ..._tableRows(ledger, dateFmt, locale, amountWidth),
                ],
              ),
            ),
          );
        },
      );

  /// Tablet: Date | Entry | Description | Debit | Credit | Balance.
  List<Widget> _tableRows(LedgerModel ledger, DateFormat dateFmt, String locale, double w) {
    final l10n = context.l10n;
    final dateW = AppSizer.sp100, noW = AppSizer.sp80;

    Widget row({
      required String date,
      required String no,
      required String description,
      String debit = '',
      String credit = '',
      required String balance,
      bool bold = false,
    }) =>
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp6),
          child: Row(
            children: [
              SizedBox(width: dateW, child: Text(date, style: Theme.of(context).textTheme.labelMedium)),
              SizedBox(
                width: noW,
                child: Text(no,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontFamily: FontFamily.robotoMono.family,
                          color: CustomColors.textPrimary,
                        )),
              ),
              Expanded(
                child: Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                      ),
                ),
              ),
              AmountCell(debit, width: w),
              AmountCell(credit, width: w),
              AmountCell(balance, width: w + AppSizer.sp20, bold: true),
            ],
          ),
        );

    return [
      Row(children: [
        ColumnHeading(l10n.entryDateLabel, width: dateW, alignEnd: false),
        ColumnHeading(l10n.entryNoLabel, width: noW, alignEnd: false),
        Expanded(child: ColumnHeading(l10n.explanationLabel, alignEnd: false)),
        ColumnHeading(l10n.balanceDebit, width: w),
        ColumnHeading(l10n.balanceCredit, width: w),
        ColumnHeading(l10n.balanceLabel, width: w + AppSizer.sp20),
      ]),
      const Divider(),
      row(
        date: dateFmt.format(context.read<LedgerViewModel>().state.from),
        no: '',
        description: l10n.balanceBroughtForward,
        balance: formatBalance(context, ledger.openingBalance),
        bold: true,
      ),
      for (final line in ledger.lines)
        row(
          date: dateFmt.format(line.date),
          no: formatEntryNo(line.entryNo),
          description: line.description,
          debit: line.debit > 0 ? Money.format(line.debit, locale) : '',
          credit: line.credit > 0 ? Money.format(line.credit, locale) : '',
          balance: formatBalance(context, line.balance),
        ),
      const Divider(),
      row(
        date: dateFmt.format(context.read<LedgerViewModel>().state.to),
        no: '',
        description: l10n.balanceCarriedDown,
        debit: Money.format(ledger.periodDebit, locale),
        credit: Money.format(ledger.periodCredit, locale),
        balance: formatBalance(context, ledger.closingBalance),
        bold: true,
      ),
      if (ledger.lines.isEmpty) _noActivity(),
    ];
  }

  /// Phone: one block per line, amount and running balance on the right.
  List<Widget> _compactRows(LedgerModel ledger, DateFormat dateFmt, String locale, double w) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;

    Widget summary(String label, int balance) => Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp8),
          child: Row(children: [
            Expanded(child: Text(label, style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700))),
            AmountCell(formatBalance(context, balance), width: w + AppSizer.sp30, bold: true),
          ]),
        );

    return [
      summary(l10n.balanceBroughtForward, ledger.openingBalance),
      const Divider(height: 1),
      for (final line in ledger.lines) ...[
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: textTheme.labelMedium),
                    Text(
                      '${dateFmt.format(line.date)} · ${formatEntryNo(line.entryNo)}',
                      style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AmountCell(
                    line.debit > 0
                        ? '${Money.format(line.debit, locale)} ${l10n.drShort}'
                        : '${Money.format(line.credit, locale)} ${l10n.crShort}',
                    width: w + AppSizer.sp30,
                  ),
                  AmountCell(
                    formatBalance(context, line.balance),
                    width: w + AppSizer.sp30,
                    color: CustomColors.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
      if (ledger.lines.isEmpty) _noActivity(),
      summary(l10n.balanceCarriedDown, ledger.closingBalance),
    ];
  }

  /// Dr | Cr side by side (stacked on phones), each Date | Particulars |
  /// Folio | Amount, balanced off with c/d and brought down.
  List<Widget> _tAccountRows(
    LedgerModel ledger,
    DateFormat dateFmt,
    String locale,
    bool compact,
    DateTime from,
    DateTime to,
  ) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final t = TAccountModel.fromLedger(
      ledger,
      from: from,
      to: to,
      balanceBd: l10n.balanceBd,
      balanceCd: l10n.balanceCd,
      sundries: l10n.sundries,
      folio: formatEntryNo,
    );
    final amountW = compact ? AppSizer.sp80 : AppSizer.sp96;
    final small = textTheme.labelSmall;
    final mono = textTheme.labelMedium?.copyWith(fontFamily: FontFamily.robotoMono.family);

    Widget item(TAccountItem i) => Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: AppSizer.sp70, child: Text(DateFormat.MMMd(locale).format(i.date), style: small)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.particulars,
                        style: textTheme.labelMedium?.copyWith(fontWeight: i.isBalance ? FontWeight.w700 : null)),
                    if (i.folio case final f?)
                      Text(f, style: small?.copyWith(color: CustomColors.textSecondary)),
                  ],
                ),
              ),
              SizedBox(
                width: amountW,
                child: Text(Money.format(i.amount, locale), textAlign: TextAlign.right, style: mono),
              ),
            ],
          ),
        );

    Widget side(String title, List<TAccountItem> items, TAccountItem? bd) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            const Divider(),
            for (final i in items) item(i),
            if (items.isEmpty) SizedBox(height: AppSizer.sp24),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: amountW,
                padding: EdgeInsets.symmetric(vertical: AppSizer.sp4),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: CustomColors.textDefault),
                    bottom: BorderSide(color: CustomColors.textDefault, width: 3),
                  ),
                ),
                child: Text(Money.format(t.total, locale),
                    textAlign: TextAlign.right, style: mono?.copyWith(fontWeight: FontWeight.w700)),
              ),
            ),
            if (bd != null) item(bd),
          ],
        );

    final (bdDebit, bd) = t.broughtDown;
    final debit = side(l10n.balanceDebit, t.debits, bdDebit ? bd : null);
    final credit = side(l10n.balanceCredit, t.credits, bdDebit ? null : bd);
    if (ledger.lines.isEmpty && ledger.openingBalance == 0) return [_noActivity()];
    if (compact) return [debit, SizedBox(height: AppSizer.sp20), credit];
    return [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: debit),
            const VerticalDivider(width: 32, thickness: 1.5, color: CustomColors.textDefault),
            Expanded(child: credit),
          ],
        ),
      ),
    ];
  }

  Widget _noActivity() => Padding(
        padding: EdgeInsets.symmetric(vertical: AppSizer.sp12),
        child: Text(
          context.l10n.ledgerNoActivity,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
        ),
      );
}
