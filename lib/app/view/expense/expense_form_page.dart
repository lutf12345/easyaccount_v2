import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/expense/expense_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/expense/expense_form_view_model.dart';
import '../base_stateful_page.dart';
import '../reports/widgets/report_widgets.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import 'widgets/expense_labels.dart';
import '../widgets/app_choice_chip.dart';

/// Record an expense in plain words: how much, what for, paid from where
/// (or not paid yet), when, to whom, and a receipt photo. Pops `true` once
/// saved.
class ExpenseFormPage extends BaseStatefulPage {
  const ExpenseFormPage({super.key});

  static Future<bool?> open(BuildContext context) {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return Future.value(false);
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => ExpenseFormViewModel(companyId: companyId),
          child: const ExpenseFormPage(),
        ),
      ),
    );
  }

  @override
  State<ExpenseFormPage> createState() => _ExpenseFormPageState();
}

class _ExpenseFormPageState extends BaseStatefulState<ExpenseFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _payee = TextEditingController();
  final _note = TextEditingController();
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ExpenseFormViewModel>().start();
    });
  }

  @override
  void dispose() {
    _payee.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.actionRecordExpense));

  /// The camera exists on phones only; desktop and web pick a file.
  bool get _hasCamera =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _pickReceipt(ImageSource source) async {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    final dot = file.name.lastIndexOf('.');
    final ext = dot < 0 ? 'jpg' : file.name.substring(dot + 1).toLowerCase();
    if (!mounted) return;
    context.read<ExpenseFormViewModel>().setReceipt(
          ReceiptFile(bytes: bytes, extension: ext == 'jpeg' ? 'jpg' : ext),
        );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final vm = context.read<ExpenseFormViewModel>();
    final res = await vm.save(payee: _payee.text, note: _note.text);
    if (!mounted || !res.isComplete) return;
    final l10n = context.l10n;
    final amount = Money.format(vm.state.amount, Localizations.localeOf(context).toLanguageTag());
    vm.consumed();
    showSnackBarMessage(vm.state.notPaidYet ? l10n.expenseBillSaved(amount) : l10n.expenseSaved(amount));
    Navigator.of(context).pop(true);
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<ExpenseFormViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<ExpenseFormViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<ExpenseFormViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<ExpenseFormViewModel>();
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;
    final busy = state.isSaving;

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
                    MoneyField(
                      label: l10n.amountLabel,
                      isRequired: true,
                      large: true,
                      autofocus: true,
                      enabled: !busy,
                      onChanged: vm.setAmount,
                    ),
                    LabeledField(
                      l10n.expenseWhatFor,
                      isRequired: true,
                      child: Wrap(
                        spacing: AppSizer.sp8,
                        runSpacing: AppSizer.sp8,
                        children: [
                          for (final c in state.categories)
                            AppChoiceChip(
                              avatar: Icon(c.iconData, size: AppSizer.sp18),
                              label: Text(c.label(context)),
                              selected: c.id == state.categoryId,
                              onSelected: busy ? null : (_) => vm.setCategory(c.id),
                            ),
                        ],
                      ),
                    ),
                    LabeledField(
                      l10n.expensePaidFrom,
                      isRequired: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSizer.sp8,
                            runSpacing: AppSizer.sp8,
                            children: [
                              for (final a in state.cashAccounts)
                                AppChoiceChip(
                                  label: Text(a.name),
                                  selected: !state.notPaidYet && a.id == state.paidFromId,
                                  onSelected: busy ? null : (_) => vm.setPaidFrom(a.id),
                                ),
                              AppChoiceChip(
                                avatar: Icon(Icons.schedule, size: AppSizer.sp18),
                                label: Text(l10n.expenseNotPaidYet),
                                selected: state.notPaidYet,
                                onSelected: busy ? null : (_) => vm.setNotPaidYet(),
                              ),
                            ],
                          ),
                          if (state.notPaidYet)
                            Padding(
                              padding: EdgeInsets.only(top: AppSizer.sp8),
                              child: Text(l10n.expenseNotPaidHint,
                                  style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary)),
                            ),
                        ],
                      ),
                    ),
                    DateField(label: l10n.entryDateLabel, value: state.date, onChanged: vm.setDate),
                    SizedBox(height: AppSizer.sp16),
                    CustomTextFormField(
                      l10n.expensePayee,
                      showOptional: true,
                      controller: _payee,
                      enabled: !busy,
                      hintText: l10n.expensePayeeHint,
                      maxLength: 100,
                      textCapitalization: TextCapitalization.words,
                    ),
                    CustomTextFormField(
                      l10n.noteLabel,
                      showOptional: true,
                      controller: _note,
                      enabled: !busy,
                      maxLength: 300,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    LabeledField(
                      l10n.receiptLabel,
                      showOptional: true,
                      child: state.receipt == null
                          ? Wrap(
                              spacing: AppSizer.sp8,
                              children: [
                                if (_hasCamera)
                                  OutlinedButton.icon(
                                    onPressed: busy ? null : () => _pickReceipt(ImageSource.camera),
                                    icon: const Icon(Icons.photo_camera_outlined),
                                    label: Text(l10n.actionTakePhoto),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: busy ? null : () => _pickReceipt(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_outlined),
                                  label: Text(l10n.actionChoosePhoto),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(AppSizer.sp8),
                                  child: Image.memory(
                                    Uint8List.fromList(state.receipt!.bytes),
                                    width: AppSizer.sp80,
                                    height: AppSizer.sp80,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => SizedBox.square(
                                      dimension: AppSizer.sp80,
                                      child: const Icon(Icons.image_outlined),
                                    ),
                                  ),
                                ),
                                SizedBox(width: AppSizer.sp12),
                                TextButton.icon(
                                  onPressed: busy ? null : () => vm.setReceipt(null),
                                  icon: const Icon(Icons.close),
                                  label: Text(l10n.actionRemove),
                                ),
                              ],
                            ),
                    ),
                    AccountingEntryPanel(
                      lines: [
                        for (final l in state.preview) (account: l.accountName, debit: l.debit, credit: l.credit),
                      ],
                    ),
                    SizedBox(height: AppSizer.sp16),
                    PrimaryButton(
                      label: l10n.actionSave,
                      isBusy: busy,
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
