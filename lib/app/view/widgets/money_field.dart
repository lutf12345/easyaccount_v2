import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/l10n.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import 'custom_text_form_field.dart';

/// An RM amount input. Reports the value in sen (0 when empty or invalid).
class MoneyField extends StatefulWidget {
  const MoneyField({
    required this.label,
    required this.onChanged,
    this.initialCents = 0,
    this.enabled = true,
    this.isRequired = false,
    this.hint,
    this.autofocus = false,
    this.large = false,
    this.marginBottom = 16,
    super.key,
  });

  final String label;
  final ValueChanged<int> onChanged;
  final int initialCents;
  final bool enabled;
  final bool isRequired;
  final String? hint;
  final bool autofocus;

  /// Bigger digits, for the one amount a screen is about.
  final bool large;
  final double marginBottom;

  @override
  State<MoneyField> createState() => _MoneyFieldState();
}

class _MoneyFieldState extends State<MoneyField> {
  late final TextEditingController _controller = TextEditingController(text: Money.toInput(widget.initialCents));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CustomTextFormField(
      widget.label,
      isRequired: widget.isRequired,
      controller: _controller,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      hintText: widget.hint ?? '0.00',
      prefixIcon: SizedBox(
        width: 44,
        child: Center(
          child: Text('RM', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: CustomColors.textSecondary)),
        ),
      ),
      contentStyle: TextStyle(
        fontFamily: FontFamily.robotoMono.family,
        fontSize: widget.large ? 24 : null,
        fontWeight: widget.large ? FontWeight.w700 : null,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatter: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      autoFormatLeadingDecimal: true,
      removeLeadingZero: true,
      autoValidateMode: AutovalidateMode.onUserInteraction,
      validator: (v) {
        final text = v?.trim() ?? '';
        if (text.isEmpty) return widget.isRequired ? l10n.validationRequired : null;
        final cents = Money.parse(text);
        if (cents == null || (widget.isRequired && cents == 0)) return l10n.validationAmount;
        return null;
      },
      marginBottom: widget.marginBottom,
      onChanged: (v) => widget.onChanged(Money.parse(v) ?? 0),
    );
  }
}
