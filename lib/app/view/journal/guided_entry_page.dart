import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/journal/guided_entry_view_model.dart';
import '../base_stateful_page.dart';
import '../home/hub_list.dart';
import '../reports/widgets/report_widgets.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import '../widgets/app_choice_chip.dart';

extension GuidedTemplateLabel on GuidedTemplate {
  String title(BuildContext context) => context.l10n.guidedName(name);
  String hint(BuildContext context) => context.l10n.guidedHint(name);

  IconData get icon => switch (this) {
        GuidedTemplate.buyEquipment => Icons.kitchen_outlined,
        GuidedTemplate.takeLoan => Icons.account_balance_outlined,
        GuidedTemplate.repayLoan => Icons.payments_outlined,
        GuidedTemplate.depreciation => Icons.trending_down,
        GuidedTemplate.prepay => Icons.event_available_outlined,
        GuidedTemplate.usePrepaid => Icons.hourglass_bottom,
      };
}

/// The list of guided entries.
class GuidedEntriesPage extends BaseStatefulPage {
  const GuidedEntriesPage({super.key});

  @override
  State<GuidedEntriesPage> createState() => _GuidedEntriesPageState();
}

class _GuidedEntriesPageState extends BaseStatefulState<GuidedEntriesPage> {
  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.guidedTitle));

  @override
  Widget body() => HubList(sections: [
        (context.l10n.guidedSubtitle, [
          for (final t in GuidedTemplate.values)
            (icon: t.icon, title: t.title(context), subtitle: t.hint(context), onTap: () => GuidedEntryPage.open(context, t)),
        ]),
      ]);
}

/// One guided entry: amount, the two accounts from short lists, date, note.
class GuidedEntryPage extends BaseStatefulPage {
  const GuidedEntryPage({super.key});

  static Future<void> open(BuildContext context, GuidedTemplate template) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => GuidedEntryViewModel(companyId: companyId, template: template),
        child: const GuidedEntryPage(),
      ),
    ));
  }

  @override
  State<GuidedEntryPage> createState() => _GuidedEntryPageState();
}

class _GuidedEntryPageState extends BaseStatefulState<GuidedEntryPage> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<GuidedEntryViewModel>().start();
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.read<GuidedEntryViewModel>().template.title(context)));

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final vm = context.read<GuidedEntryViewModel>();
    final note = _note.text.trim();
    final res = await vm.save(note.isEmpty ? vm.template.title(context) : note);
    final entry = res.data;
    if (!mounted || entry == null) return;
    vm.consumed();
    final no = entry.entryNo;
    showSnackBarMessage(context.l10n.entryPosted(no == null ? '' : formatEntryNo(no)));
    Navigator.of(context).pop();
  }

  Widget _picker(String label, List<AccountModel> choices, String? selected, ValueChanged<String> onChanged) {
    final l10n = context.l10n;
    return LabeledField(
      label,
      isRequired: true,
      child: choices.isEmpty
          ? Text(l10n.guidedNoAccounts, style: const TextStyle(color: CustomColors.textCritcal))
          : Wrap(spacing: AppSizer.sp8, runSpacing: AppSizer.sp8, children: [
              for (final a in choices)
                AppChoiceChip(label: Text(a.name), selected: a.id == selected, onSelected: (_) => onChanged(a.id)),
            ]),
    );
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<GuidedEntryViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<GuidedEntryViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<GuidedEntryViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<GuidedEntryViewModel>();
    final t = vm.template;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.all(AppSizer.sp16),
          children: [
            ResponsiveCenter(
              child: Form(
                key: _formKey,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(t.hint(context), style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                  SizedBox(height: AppSizer.sp12),
                  MoneyField(label: l10n.amountLabel, isRequired: true, large: true, onChanged: vm.setAmount),
                  if (t.hasInterest) MoneyField(label: l10n.interestLabel, onChanged: vm.setInterest),
                  _picker(l10n.guidedDebitLabel(t.name), vm.debitChoices, vm.debitId, vm.setDebit),
                  _picker(l10n.guidedCreditLabel(t.name), vm.creditChoices, vm.creditId, vm.setCredit),
                  DateField(label: l10n.entryDateLabel, value: vm.date, onChanged: vm.setDate),
                  SizedBox(height: AppSizer.sp16),
                  CustomTextFormField(
                    l10n.noteLabel,
                    showOptional: true,
                    controller: _note,
                    maxLength: 200,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  AccountingEntryPanel(
                    initiallyExpanded: true,
                    lines: [for (final l in vm.preview) (account: l.accountName, debit: l.debit, credit: l.credit)],
                  ),
                  SizedBox(height: AppSizer.sp16),
                  PrimaryButton(label: l10n.actionPost, isBusy: vm.isSaving, onPressed: vm.canSave ? _save : null),
                ]),
              ),
            ),
          ],
        ),
        if (vm.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
