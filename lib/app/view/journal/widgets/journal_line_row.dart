import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/account/account_model.dart';
import '../../../model/journal/journal_entry_model.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../utils/money.dart';
import '../../widgets/custom_text_form_field.dart';
import 'account_picker_field.dart';

/// One editable journal line: account, debit, credit, remove.
/// [compact] stacks the fields for phones; otherwise one row.
class JournalLineRow extends StatefulWidget {
  const JournalLineRow({
    required this.line,
    required this.account,
    required this.accounts,
    required this.onAccount,
    required this.onDebit,
    required this.onCredit,
    required this.onRemove,
    this.compact = false,
    this.enabled = true,
    super.key,
  });

  final JournalLineDraft line;
  final AccountModel? account;
  final List<AccountModel> accounts;
  final ValueChanged<String> onAccount;
  final ValueChanged<int> onDebit;
  final ValueChanged<int> onCredit;
  final VoidCallback onRemove;
  final bool compact;
  final bool enabled;

  @override
  State<JournalLineRow> createState() => _JournalLineRowState();
}

class _JournalLineRowState extends State<JournalLineRow> {
  late final TextEditingController _debit = TextEditingController(text: Money.toInput(widget.line.debit));
  late final TextEditingController _credit = TextEditingController(text: Money.toInput(widget.line.credit));
  final _debitFocus = FocusNode();
  final _creditFocus = FocusNode();

  @override
  void didUpdateWidget(JournalLineRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Typing a debit clears the credit (and vice versa) in the VM; mirror it
    // here without disturbing what the user is typing ("12." stays "12.").
    _sync(_debit, widget.line.debit);
    _sync(_credit, widget.line.credit);
  }

  void _sync(TextEditingController c, int cents) {
    if ((Money.parse(c.text) ?? 0) != cents) c.text = Money.toInput(cents);
  }

  @override
  void dispose() {
    _debit.dispose();
    _credit.dispose();
    _debitFocus.dispose();
    _creditFocus.dispose();
    super.dispose();
  }

  Widget _amountField(
    TextEditingController controller,
    String label,
    ValueChanged<int> onChanged, {
    required FocusNode focusNode,
    FocusNode? nextFocusNode,
  }) =>
      CustomTextFormField(
        label,
        controller: controller,
        focusNode: focusNode,
        nextFocusNode: nextFocusNode,
        enabled: widget.enabled,
        textAlign: TextAlign.right,
        contentStyle: TextStyle(fontFamily: FontFamily.robotoMono.family),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: nextFocusNode != null ? TextInputAction.next : TextInputAction.done,
        inputFormatter: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        autoFormatLeadingDecimal: true,
        removeLeadingZero: true,
        autoValidateMode: AutovalidateMode.onUserInteraction,
        validator: (v) =>
            (v != null && v.trim().isNotEmpty && Money.parse(v) == null) ? context.l10n.validationAmount : null,
        marginBottom: 0,
        onChanged: (v) => onChanged(Money.parse(v) ?? 0),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picker = AccountPickerField(
      accounts: widget.accounts,
      selected: widget.account,
      enabled: widget.enabled,
      onSelected: (a) => widget.onAccount(a.id),
    );
    final debit = _amountField(
      _debit,
      l10n.balanceDebit,
      widget.onDebit,
      focusNode: _debitFocus,
      nextFocusNode: _creditFocus,
    );
    final credit = _amountField(_credit, l10n.balanceCredit, widget.onCredit, focusNode: _creditFocus);
    final remove = IconButton(
      tooltip: l10n.actionDelete,
      icon: const Icon(Icons.close, color: CustomColors.iconDefault),
      onPressed: widget.enabled ? widget.onRemove : null,
    );

    if (widget.compact) {
      return Card(
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSizer.sp12, AppSizer.sp12, AppSizer.sp4, AppSizer.sp12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    picker,
                    SizedBox(height: AppSizer.sp8),
                    Row(
                      children: [
                        Expanded(child: debit),
                        SizedBox(width: AppSizer.sp8),
                        Expanded(child: credit),
                      ],
                    ),
                  ],
                ),
              ),
              remove,
            ],
          ),
        ),
      );
    }

    // Credit lines are indented, as in a written journal.
    final isCredit = widget.line.credit > 0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSizer.sp4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: isCredit ? AppSizer.sp24 : 0),
          Expanded(flex: 5, child: picker),
          SizedBox(width: AppSizer.sp8),
          Expanded(flex: 2, child: debit),
          SizedBox(width: AppSizer.sp8),
          Expanded(flex: 2, child: credit),
          remove,
        ],
      ),
    );
  }
}
