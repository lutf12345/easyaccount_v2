import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/journal/journal_entry_form_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/app_date_picker.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import 'widgets/entry_labels.dart';
import 'widgets/journal_line_row.dart';
import '../widgets/alert_dialog.dart';

/// Write a new entry or edit a draft. Pops the saved entry, or null.
class JournalEntryFormPage extends BaseStatefulPage {
  const JournalEntryFormPage({super.key});

  /// Opens the form with its own VM. [entry] must be a draft.
  static Future<JournalEntryModel?> open(BuildContext context, {JournalEntryModel? entry}) {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return Future.value(null);
    return Navigator.of(context).push<JournalEntryModel>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => JournalEntryFormViewModel(companyId: companyId, existing: entry),
          child: const JournalEntryFormPage(),
        ),
      ),
    );
  }

  @override
  State<JournalEntryFormPage> createState() => _JournalEntryFormPageState();
}

class _JournalEntryFormPageState extends BaseStatefulState<JournalEntryFormPage> {
  late final JournalEntryFormViewModel _vm = context.read<JournalEntryFormViewModel>();
  late final TextEditingController _description = TextEditingController(text: _vm.state.description);
  late final TextEditingController _reference = TextEditingController(text: _vm.state.reference);
  final _referenceFocus = FocusNode();
  final _descriptionFocus = FocusNode();
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _vm.loadAccounts();
    });
  }

  @override
  void dispose() {
    _description.dispose();
    _reference.dispose();
    _referenceFocus.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() =>
      AppBar(title: Text(_vm.isEdit ? context.l10n.editEntryTitle : context.l10n.newEntryTitle));

  /// [fieldContext] is the date field's, so the calendar opens beside it.
  Future<void> _pickDate(BuildContext fieldContext) async {
    FocusScope.of(context).unfocus();
    final picked = await showAppDatePicker(fieldContext, initialDate: _vm.state.date);
    if (picked != null) _vm.setDate(picked);
  }

  Future<void> _save({required bool post}) async {
    FocusScope.of(context).unfocus();
    if (post && !await _confirmPost()) return;
    final res = await _vm.save(post: post);
    if (!mounted || !res.isComplete) return;
    Navigator.of(context).pop(res.data);
  }

  Future<bool> _confirmPost() async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        title: l10n.postEntryTitle,
        description: l10n.postEntryMessage,
        confirmButtonText: l10n.actionPost,
      ),
    );
    return ok ?? false;
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<JournalEntryFormViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<JournalEntryFormViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      _vm.consumed();
    });

    final isLoading = context.select<JournalEntryFormViewModel, bool>((vm) => vm.state.isLoadingAccounts);

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = WindowSize.fromWidth(constraints.maxWidth).isCompact;
                  return ListView(
                    padding: EdgeInsets.all(AppSizer.sp16),
                    children: [
                      ResponsiveCenter(
                        maxWidth: 960,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _header(context, compact),
                            SizedBox(height: AppSizer.sp20),
                            _lines(compact),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            _bottomBar(),
          ],
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  /// [context] is the LayoutBuilder's, so `select` subscribes it.
  Widget _header(BuildContext context, bool compact) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final (date, type, isSaving) = context.select<JournalEntryFormViewModel, (DateTime, EntryType, bool)>(
      (vm) => (vm.state.date, vm.state.type, vm.state.isSaving),
    );

    final dateField = LabeledField(
      l10n.entryDateLabel,
      isRequired: true,
      child: Builder(
        builder: (fieldContext) => InkWell(
          onTap: isSaving ? null : () => _pickDate(fieldContext),
          borderRadius: BorderRadius.circular(AppSizer.sp8),
          child: InputDecorator(
            decoration: appInputDecoration(suffixIcon: const Icon(Icons.calendar_today_outlined)),
            child: Text(DateFormat.yMMMd(locale).format(date), style: Theme.of(context).textTheme.labelLarge),
          ),
        ),
      ),
    );
    final typeField = LabeledField(
      l10n.entryTypeLabel,
      isRequired: true,
      child: DropdownButtonFormField<EntryType>(
        initialValue: type,
        decoration: appInputDecoration(),
        style: appFieldTextStyle(context),
        items: [
          for (final t in EntryType.userSelectable) DropdownMenuItem(value: t, child: Text(t.label(context))),
        ],
        onChanged: isSaving ? null : (t) => _vm.setType(t ?? EntryType.general),
      ),
    );
    final referenceField = CustomTextFormField(
      l10n.referenceLabel,
      showOptional: true,
      controller: _reference,
      focusNode: _referenceFocus,
      nextFocusNode: _descriptionFocus,
      enabled: !isSaving,
      autoCorrect: false,
      textInputAction: TextInputAction.next,
      maxLength: 50,
      onChanged: _vm.setReference,
    );
    final descriptionField = CustomTextFormField(
      l10n.explanationLabel,
      isRequired: true,
      controller: _description,
      focusNode: _descriptionFocus,
      enabled: !isSaving,
      hintText: l10n.explanationHint,
      maxLength: 500,
      maxLines: 2,
      minLines: 1,
      textCapitalization: TextCapitalization.sentences,
      marginBottom: 0,
      onChanged: _vm.setDescription,
    );
    final gap = SizedBox(width: AppSizer.sp12, height: AppSizer.sp12);

    return Card(
      child: Padding(
        padding: EdgeInsets.all(AppSizer.sp16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: compact
              ? [dateField, gap, typeField, gap, referenceField, descriptionField]
              : [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: dateField),
                      gap,
                      Expanded(child: typeField),
                      gap,
                      Expanded(child: referenceField),
                    ],
                  ),
                  descriptionField,
                ],
        ),
      ),
    );
  }

  Widget _lines(bool compact) => Consumer<JournalEntryFormViewModel>(
        builder: (context, vm, _) {
          final state = vm.state;
          final l10n = context.l10n;
          final active = state.activeAccounts;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.journalLinesLabel,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              SizedBox(height: AppSizer.sp8),
              for (final line in state.lines)
                JournalLineRow(
                  key: ValueKey(line.key),
                  line: line,
                  account: state.accountById(line.accountId),
                  accounts: active,
                  compact: compact,
                  enabled: !state.isSaving,
                  onAccount: (id) => vm.setAccount(line.key, id),
                  onDebit: (c) => vm.setDebit(line.key, c),
                  onCredit: (c) => vm.setCredit(line.key, c),
                  onRemove: () => vm.removeLine(line.key),
                ),
              SizedBox(height: AppSizer.sp8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: state.isSaving ? null : vm.addLine,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.actionAddLine),
                ),
              ),
            ],
          );
        },
      );

  Widget _bottomBar() => Consumer<JournalEntryFormViewModel>(
        builder: (context, vm, _) {
          final state = vm.state;
          final l10n = context.l10n;
          final textTheme = Theme.of(context).textTheme;
          final locale = Localizations.localeOf(context).toLanguageTag();
          final blocker = state.postBlocker;
          final mono = textTheme.labelLarge?.copyWith(
            fontFamily: FontFamily.robotoMono.family,
            fontWeight: FontWeight.w700,
          );

          return Material(
            color: CustomColors.surfaceDefault,
            elevation: 8,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp12, AppSizer.sp16, AppSizer.sp12),
                child: ResponsiveCenter(
                  maxWidth: 960,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(l10n.totalLabel, style: textTheme.labelLarge),
                          SizedBox(width: AppSizer.sp12),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                children: [
                                  Text('${l10n.balanceDebit} ', style: textTheme.labelMedium),
                                  Text(Money.format(state.totalDebit, locale), style: mono),
                                  SizedBox(width: AppSizer.sp16),
                                  Text('${l10n.balanceCredit} ', style: textTheme.labelMedium),
                                  Text(Money.format(state.totalCredit, locale), style: mono),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppSizer.sp4),
                      Row(
                        children: [
                          Icon(
                            blocker == null ? Icons.check_circle : Icons.error_outline,
                            size: AppSizer.sp16,
                            color: blocker == null ? CustomColors.iconSuccess : CustomColors.iconWarning,
                          ),
                          SizedBox(width: AppSizer.sp6),
                          Expanded(
                            child: Text(
                              _statusText(state),
                              style: textTheme.labelMedium?.copyWith(
                                color: blocker == null ? CustomColors.textSuccessNew : CustomColors.textWarning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppSizer.sp12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(AppSizer.sp48)),
                              onPressed: state.canSaveDraft ? () => _save(post: false) : null,
                              child: Text(l10n.actionSaveDraft),
                            ),
                          ),
                          SizedBox(width: AppSizer.sp12),
                          Expanded(
                            child: PrimaryButton(
                              label: l10n.actionPost,
                              isBusy: state.isSaving,
                              onPressed: state.canPost ? () => _save(post: true) : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );

  /// The amount out of balance first, since that's what users fix most.
  String _statusText(JournalEntryFormState state) {
    final l10n = context.l10n;
    if (state.difference != 0) {
      final locale = Localizations.localeOf(context).toLanguageTag();
      return l10n.differenceLabel(Money.format(state.difference.abs(), locale));
    }
    return switch (state.postBlocker) {
      null => l10n.balancedLabel,
      PostBlocker.noDescription => l10n.postBlockerDescription,
      PostBlocker.incompleteLine => l10n.postBlockerIncompleteLine,
      PostBlocker.tooFewLines => l10n.postBlockerTooFewLines,
      PostBlocker.unbalanced => l10n.postBlockerUnbalanced,
    };
  }
}
