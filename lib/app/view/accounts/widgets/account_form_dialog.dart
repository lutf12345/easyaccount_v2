import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/account/account_model.dart';
import '../../../model/network/error_model.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../viewmodel/accounts/chart_of_accounts_view_model.dart';
import '../../widgets/custom_text_form_field.dart';
import '../../widgets/form_fields.dart';
import 'account_labels.dart';
import 'account_template_picker.dart';
import '../../widgets/alert_dialog.dart';

/// Create or edit an account. Saves through [ChartOfAccountsViewModel] and
/// stays open on failure so the input isn't lost. Pops `true` when saved.
class AccountFormDialog extends StatefulWidget {
  const AccountFormDialog({this.account, super.key});

  /// Null to create a new account.
  final AccountModel? account;

  static Future<bool?> show(BuildContext context, {AccountModel? account}) =>
      showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountFormDialog(account: account),
      );

  @override
  State<AccountFormDialog> createState() => _AccountFormDialogState();
}

class _AccountFormDialogState extends State<AccountFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _description;
  final _codeFocus = FocusNode();
  final _nameFocus = FocusNode();
  final _descriptionFocus = FocusNode();
  late AccountSubtype _subtype;
  late bool _isContra;
  late bool _isActive;
  late bool _isCash;
  CashFlowActivity? _cashFlowActivity;

  /// The last code this form filled in itself; replaced when the group
  /// changes, unlike a code the user typed.
  String? _suggestedCode;
  String? _error;

  bool get _isEdit => widget.account != null;
  bool get _isSystem => widget.account?.isSystem ?? false;

  @override
  void initState() {
    super.initState();
    final a = widget.account;
    _code = TextEditingController(text: a?.code ?? '');
    _name = TextEditingController(text: a?.name ?? '');
    _description = TextEditingController(text: a?.description ?? '');
    _subtype = a?.subtype ?? AccountSubtype.operatingExpense;
    _isContra = a?.isContra ?? false;
    _isActive = a?.isActive ?? true;
    _isCash = a?.isCash ?? false;
    _cashFlowActivity = a?.cashFlowActivity;
    if (a == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _suggestCode();
      });
    }
  }

  /// Fills the code for a new account unless the user typed one.
  void _suggestCode() {
    if (_isEdit) return;
    final current = _code.text.trim();
    if (current.isNotEmpty && current != _suggestedCode) return;
    final code = context.read<ChartOfAccountsViewModel>().state.suggestCode(_subtype);
    if (code == null) return;
    _suggestedCode = code;
    _code.text = code;
  }

  void _setSubtype(AccountSubtype subtype) {
    setState(() {
      _subtype = subtype;
      if (subtype != AccountSubtype.currentAsset) _isCash = false;
      _cashFlowActivity = null;
    });
    _suggestCode();
  }

  Future<void> _pickTemplate() async {
    final t = await AccountTemplatePicker.show(context);
    if (t == null || !mounted) return;
    setState(() {
      _name.text = t.name;
      _subtype = t.subtype;
      _isContra = t.isContra;
      _isCash = t.isCash;
      _cashFlowActivity = t.cashFlowActivity;
    });
    _suggestCode();
  }

  /// Sole-proprietor groups, plus the account's own group if it uses another.
  List<AccountSubtype> get _subtypeOptions => [
        for (final s in AccountSubtype.values)
          if ((!s.isCompanyOnly && s != AccountSubtype.incomeSummary) || s == _subtype) s,
      ];

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _description.dispose();
    _codeFocus.dispose();
    _nameFocus.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final vm = context.read<ChartOfAccountsViewModel>();
    final res = await vm.save(
      AccountDraft(
        code: _code.text,
        name: _name.text,
        subtype: _subtype,
        isContra: _isContra,
        description: _description.text,
        isActive: _isActive,
        isCash: _isCash,
        cashFlowActivity: _cashFlowActivity,
      ),
      existing: widget.account,
    );
    if (!mounted) return;
    if (res.isComplete) {
      Navigator.of(context).pop(true);
    } else if (vm.urgentError.isUrgent) {
      Navigator.of(context).pop(false); // the page shows "session expired"
    } else {
      setState(() => _error = errorMessageOf(res.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isSaving = context
        .select<ChartOfAccountsViewModel, bool>((vm) => vm.state.isSaving);
    final type = _subtype.type;
    final normalSide = _isContra ? type.normalBalance.opposite : type.normalBalance;
    final locked = isSaving || _isSystem;
    final secondary = Theme.of(context).textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary);
    final gap = SizedBox(height: AppSizer.sp16);
    final error = _error;

    return AppAlertDialog(
      title: _isEdit ? l10n.editAccountTitle : l10n.addAccountTitle,
      errorText: error,
      minWidth: 320,
      isLoading: isSaving,
      confirmButtonText: l10n.actionSave,
      onConfirmPressed: _save,
      onCancelPressed: () => Navigator.of(context).pop(false),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isSystem) ...[
              Container(
                padding: EdgeInsets.all(AppSizer.sp12),
                decoration: BoxDecoration(
                  color: CustomColors.surfaceWarningSubdued,
                  borderRadius: BorderRadius.circular(AppSizer.sp8),
                ),
                child: Text(l10n.systemAccountNotice, style: Theme.of(context).textTheme.labelMedium),
              ),
              gap,
            ],
            if (!_isEdit) ...[
              OutlinedButton.icon(
                onPressed: isSaving ? null : _pickTemplate,
                icon: const Icon(Icons.list_alt),
                label: Text(l10n.actionPickFromList),
              ),
              gap,
            ],
            LabeledField(
              l10n.accountGroupLabel,
              isRequired: true,
              child: DropdownButtonFormField<AccountSubtype>(
                key: ValueKey(_subtype),
                initialValue: _subtype,
                isExpanded: true,
                decoration: appInputDecoration(),
                style: appFieldTextStyle(context),
                items: [
                  for (final s in _subtypeOptions)
                    DropdownMenuItem(
                      value: s,
                      child: Text('${s.type.label(context)} · ${s.label(context)}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: locked ? null : (s) => s == null ? null : _setSubtype(s),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: AppSizer.sp4, bottom: AppSizer.sp12, left: AppSizer.sp4),
              child: Text(_subtype.section(context), style: secondary),
            ),
            CustomTextFormField(
              l10n.accountCodeLabel,
              isRequired: true,
              controller: _code,
              focusNode: _codeFocus,
              nextFocusNode: _nameFocus,
              autoCorrect: false,
              textInputAction: TextInputAction.next,
              maxLength: 20,
              validator: Validators.code(context),
              marginBottom: AppSizer.sp8,
            ),
            CustomTextFormField(
              l10n.accountNameLabel,
              isRequired: true,
              controller: _name,
              focusNode: _nameFocus,
              nextFocusNode: _descriptionFocus,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 200,
              validator: Validators.required(context),
              marginBottom: AppSizer.sp8,
            ),
            CustomTextFormField(
              l10n.descriptionLabel,
              showOptional: true,
              controller: _description,
              focusNode: _descriptionFocus,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
              maxLength: 500,
              marginBottom: 0,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isContra,
              activeThumbColor: CustomColors.actionPrimaryDefault,
              title: Text(l10n.contraAccountLabel),
              subtitle:
                  Text(l10n.normalBalanceHint(normalSide.label(context))),
              onChanged:
                  locked ? null : (v) => setState(() => _isContra = v),
            ),
            if (_subtype == AccountSubtype.currentAsset)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isCash,
                activeThumbColor: CustomColors.actionPrimaryDefault,
                title: Text(l10n.isCashLabel),
                subtitle: Text(l10n.isCashHint),
                onChanged: locked ? null : (v) => setState(() => _isCash = v),
              ),
            if (_isEdit && !_isSystem)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isActive,
                activeThumbColor: CustomColors.actionPrimaryDefault,
                title: Text(l10n.activeLabel),
                onChanged:
                    isSaving ? null : (v) => setState(() => _isActive = v),
              ),
          ],
        ),
      ),
    );
  }
}
