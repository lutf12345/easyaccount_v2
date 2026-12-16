import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/shop_repository.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/shop/owner_money_view_model.dart';
import '../base_stateful_page.dart';
import '../reports/widgets/report_widgets.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import '../widgets/app_choice_chip.dart';

/// "Owner put money in" / "Owner took money out": amount, which cash or bank
/// account, date and note. Pops `true` once saved.
class OwnerMoneyPage extends BaseStatefulPage {
  const OwnerMoneyPage({super.key});

  static Future<bool?> open(BuildContext context, OwnerMoneyKind kind) {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return Future.value(false);
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => OwnerMoneyViewModel(companyId: companyId, kind: kind),
          child: const OwnerMoneyPage(),
        ),
      ),
    );
  }

  @override
  State<OwnerMoneyPage> createState() => _OwnerMoneyPageState();
}

class _OwnerMoneyPageState extends BaseStatefulState<OwnerMoneyPage> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OwnerMoneyViewModel>().start();
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  String _title(OwnerMoneyKind kind) =>
      kind == OwnerMoneyKind.capitalIn ? context.l10n.actionOwnerIn : context.l10n.actionOwnerOut;

  @override
  PreferredSizeWidget? appbar() =>
      AppBar(title: Text(_title(context.select<OwnerMoneyViewModel, OwnerMoneyKind>((vm) => vm.state.kind))));

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final vm = context.read<OwnerMoneyViewModel>();
    final note = _note.text.trim();
    final res = await vm.save(note.isEmpty ? _title(vm.state.kind) : note);
    if (!mounted || !res.isComplete) return;
    final l10n = context.l10n;
    final amount = Money.format(vm.state.amount, Localizations.localeOf(context).toLanguageTag());
    vm.consumed();
    showSnackBarMessage(
      vm.state.kind == OwnerMoneyKind.capitalIn ? l10n.ownerMoneyInSaved(amount) : l10n.ownerMoneyOutSaved(amount),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<OwnerMoneyViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<OwnerMoneyViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<OwnerMoneyViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<OwnerMoneyViewModel>();
    final state = vm.state;
    final isIn = state.kind == OwnerMoneyKind.capitalIn;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.all(AppSizer.sp16),
          children: [
            ResponsiveCenter(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<OwnerMoneyKind>(
                      segments: [
                        ButtonSegment(
                          value: OwnerMoneyKind.capitalIn,
                          icon: const Icon(Icons.south_west),
                          label: Text(l10n.actionOwnerIn),
                        ),
                        ButtonSegment(
                          value: OwnerMoneyKind.drawing,
                          icon: const Icon(Icons.north_east),
                          label: Text(l10n.actionOwnerOut),
                        ),
                      ],
                      selected: {state.kind},
                      onSelectionChanged: state.isSaving ? null : (s) => vm.setKind(s.first),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSizer.sp12),
                      child: Text(
                        isIn ? l10n.ownerMoneyInHint : l10n.ownerMoneyOutHint,
                        style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                      ),
                    ),
                    MoneyField(
                      label: l10n.amountLabel,
                      isRequired: true,
                      large: true,
                      autofocus: true,
                      enabled: !state.isSaving,
                      onChanged: vm.setAmount,
                    ),
                    LabeledField(
                      isIn ? l10n.ownerMoneyIntoLabel : l10n.ownerMoneyFromLabel,
                      isRequired: true,
                      child: Wrap(
                        spacing: AppSizer.sp8,
                        runSpacing: AppSizer.sp8,
                        children: [
                          for (final a in state.cashAccounts)
                            AppChoiceChip(
                              label: Text(a.name),
                              selected: a.id == state.cashAccountId,
                              onSelected: state.isSaving ? null : (_) => vm.setCashAccount(a.id),
                            ),
                        ],
                      ),
                    ),
                    DateField(label: l10n.entryDateLabel, value: state.date, onChanged: vm.setDate),
                    SizedBox(height: AppSizer.sp16),
                    CustomTextFormField(
                      l10n.noteLabel,
                      showOptional: true,
                      controller: _note,
                      enabled: !state.isSaving,
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    AccountingEntryPanel(
                      lines: [
                        for (final l in state.preview) (account: l.accountName, debit: l.debit, credit: l.credit),
                      ],
                    ),
                    SizedBox(height: AppSizer.sp16),
                    PrimaryButton(
                      label: l10n.actionSave,
                      isBusy: state.isSaving,
                      onPressed: state.canSave ? _save : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (state.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
