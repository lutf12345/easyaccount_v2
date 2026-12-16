import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:upsi_accounting/app/utils/app_sizer.dart';
import 'package:upsi_accounting/app/utils/constant.dart';
import 'package:upsi_accounting/app/utils/util.dart';
import 'package:upsi_accounting/app/view/widgets/field_label.dart';

/// The app's text input: a [FieldLabel] above a [TextFormField].
///
/// Focus is managed here:
/// - Without a [focusNode] the field owns (and disposes) one.
/// - Submitting moves focus to [nextFocusNode]; with none, a
///   [TextInputAction.done] (or unset) action closes the keyboard.
/// - Tapping outside the field unfocuses it ([unfocusOnTapOutside]).
///
/// An empty [title] hides the label (e.g. search fields that use [hintText]).
class CustomTextFormField extends StatefulWidget {
  const CustomTextFormField(
    this.title, {
    super.key,
    this.isRequired = false,
    this.controller,
    this.validator,
    this.onChanged,
    this.initialValue,
    this.readOnly = false,
    this.enabled = true,
    this.obscureText = false,
    this.autoFormatLeadingDecimal = false,
    this.focusNode,
    this.nextFocusNode,
    this.autofocus = false,
    this.unfocusOnTapOutside = true,
    this.onFieldSubmitted,
    this.customTextFormFieldTheme = CustomTextFormFieldTheme.edit,
    this.inputDecoration,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.marginBottom = 16,
    this.autoValidateMode,
    this.inputFormatter,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.showOptional,
    this.textInputAction,
    this.onTap,
    this.formFieldKey,
    this.disable = false,
    this.titleStyle,
    this.contentStyle,
    this.onEditingComplete,
    this.autoCorrect = true,
    this.autofillHints,
    this.textAlign = TextAlign.start,
    this.removeLeadingZero = false,
    this.isError = false,
    this.errorText,
    this.hasDetails = false,
    this.hintText,
    this.height,
    this.contentPaddingVertical,
    this.useOldErrorMessageLayout = true,
  });

  final String title;
  final bool? isRequired;
  final String? initialValue;
  final bool readOnly;
  final bool enabled;
  final bool obscureText;
  final bool autoFormatLeadingDecimal;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;

  /// Supply one to focus this field from outside; otherwise one is created.
  final FocusNode? focusNode;

  /// Focused when this field is submitted (keyboard "next").
  final FocusNode? nextFocusNode;
  final bool autofocus;
  final bool unfocusOnTapOutside;
  final void Function(String)? onFieldSubmitted;
  final CustomTextFormFieldTheme? customTextFormFieldTheme;

  /// Merged under this widget's styling (borders, fill, padding).
  final InputDecoration? inputDecoration;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final double? marginBottom;
  final AutovalidateMode? autoValidateMode;
  final List<TextInputFormatter>? inputFormatter;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final bool? showOptional;
  final TextInputAction? textInputAction;
  final void Function()? onTap;
  final Key? formFieldKey;
  final bool disable;
  final TextStyle? titleStyle;
  final TextStyle? contentStyle;
  final void Function()? onEditingComplete;
  final bool autoCorrect;
  final Iterable<String>? autofillHints;
  final TextAlign textAlign;

  /// Strips a leading zero ("05" → "5"). Meant for numeric fields only.
  final bool removeLeadingZero;
  final bool isError;
  final String? errorText;
  final bool hasDetails;
  final String? hintText;
  final double? height;
  final double? contentPaddingVertical;
  // Note to Developer: This parameter () is addded to ensure that error message under field does not
  // break the layout due to older design.
  // Please remove this parameter once the older design is removed.
  final bool useOldErrorMessageLayout;

  @override
  State<CustomTextFormField> createState() => _CustomTextFormFieldState();
}

class _CustomTextFormFieldState extends State<CustomTextFormField> {
  FocusNode? _ownFocusNode;

  FocusNode get _focusNode => widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  /// An error passed in via [CustomTextFormField.errorText] replaces the
  /// validator's message, which is then hidden.
  bool get _showExternalError => widget.isError && (widget.errorText?.isNotEmpty ?? false);

  @override
  void didUpdateWidget(CustomTextFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != null && _ownFocusNode != null) {
      _ownFocusNode!.dispose();
      _ownFocusNode = null;
    }
  }

  @override
  void dispose() {
    _ownFocusNode?.dispose();
    super.dispose();
  }

  void _onValueChanged(String value) {
    var formattedValue = value;
    if (widget.autoFormatLeadingDecimal && formattedValue.shouldFormatLeadingDecimal()) {
      formattedValue = value.formatLeadingDecimal();
    }

    if (widget.removeLeadingZero && formattedValue.shouldFormatLeadingZero()) {
      formattedValue = formattedValue.removeLeadingZero();
    }

    final controller = widget.controller;
    if (formattedValue != value && controller != null) {
      controller.value = TextEditingValue(
        text: formattedValue,
        selection: TextSelection.collapsed(offset: formattedValue.length),
      );
    }

    widget.onChanged?.call(formattedValue);
  }

  void _onFieldSubmitted(String value) {
    final next = widget.nextFocusNode;
    if (next != null) {
      next.requestFocus();
    } else if (widget.textInputAction == null || widget.textInputAction == TextInputAction.done) {
      _focusNode.unfocus();
    }
    widget.onFieldSubmitted?.call(value);
  }

  void _onTapOutside(PointerDownEvent event) {
    if (widget.unfocusOnTapOutside && _focusNode.hasFocus) _focusNode.unfocus();
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color),
      );

  InputDecoration _decoration(TextTheme textTheme) {
    final borderColor = widget.isError ? CustomColors.actionCriticalDefault : CustomColors.borderDefault;
    final base = widget.inputDecoration ?? const InputDecoration();
    return base.copyWith(
      hintText: widget.hintText ?? base.hintText,
      hintStyle: base.hintStyle ??
          textTheme.labelLarge?.copyWith(
            fontSize: AppSizer.sp16,
            color: CustomColors.textSecondary,
          ),
      prefixIcon: widget.prefixIcon ?? base.prefixIcon,
      suffixIcon: widget.suffixIcon ?? base.suffixIcon,
      errorStyle: _showExternalError
          ? const TextStyle(height: 0, fontSize: 0, color: Colors.transparent)
          : base.errorStyle,
      fillColor: widget.disable
          ? CustomColors.textfieldDisabled
          : widget.isError
              ? CustomColors.surfaceCriticalSubdued
              : Colors.white,
      filled: true,
      enabledBorder: _border(borderColor),
      focusedBorder: _border(borderColor),
      disabledBorder: _border(CustomColors.borderDefault),
      errorBorder: _border(CustomColors.actionCriticalDefault),
      focusedErrorBorder: _border(CustomColors.actionCriticalDefault),
      contentPadding: base.contentPadding ??
          EdgeInsets.symmetric(
            horizontal: PaddingConstant.textInputHorizontal,
            vertical: widget.contentPaddingVertical ?? AppSizer.sp14,
          ),
    );
  }

  Widget _buildErrorWidget(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: AppSizer.sp8),
      child: Row(
        children: [
          Icon(Icons.error, color: CustomColors.textCritcal, size: AppSizer.sp20),
          SizedBox(width: AppSizer.sp8),
          Expanded(
            child: Text(
              widget.errorText ?? '',
              style: theme.textTheme.bodySmall?.copyWith(color: CustomColors.textCritcal),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorWidget(BuildContext context) {
    if (!_showExternalError) return const SizedBox.shrink();
    return widget.useOldErrorMessageLayout ? _buildErrorWidget(context) : SizedBox(height: AppSizer.sp8);
  }

  Widget _buildTextField(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.customTextFormFieldTheme == CustomTextFormFieldTheme.display) {
      return Text(
        widget.initialValue ?? '',
        style: theme.textTheme.bodyMedium,
      );
    }

    final baseStyle = theme.textTheme.bodySmall?.copyWith(fontSize: AppSizer.sp16);

    return TextFormField(
      key: widget.formFieldKey,
      controller: widget.controller,
      initialValue: widget.initialValue,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      obscuringCharacter: '●',
      obscureText: widget.obscureText,
      onTap: widget.onTap,
      onTapOutside: _onTapOutside,
      textInputAction: widget.textInputAction,
      enabled: widget.enabled,
      autocorrect: widget.autoCorrect,
      readOnly: widget.readOnly,
      onChanged: _onValueChanged,
      onEditingComplete: widget.onEditingComplete,
      onFieldSubmitted: _onFieldSubmitted,
      style: baseStyle?.merge(widget.contentStyle) ?? widget.contentStyle,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      textAlign: widget.textAlign,
      textCapitalization: widget.textCapitalization,
      decoration: _decoration(theme.textTheme),
      keyboardType: widget.keyboardType,
      autovalidateMode: widget.autoValidateMode,
      inputFormatters: widget.inputFormatter,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      minLines: widget.minLines,
      maxLength: widget.maxLength,
      errorBuilder: _showExternalError ? (context, error) => const SizedBox.shrink() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasLabel = widget.title.isNotEmpty;
    return SizedBox(
      width: double.maxFinite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasLabel) ...[
            Row(
              children: [
                Expanded(
                  child: FieldLabel(
                    widget.title,
                    isRequired: widget.isRequired,
                    showOptional: widget.showOptional,
                    titleStyle: widget.titleStyle,
                  ),
                ),
                if (widget.hasDetails) ...[
                  SizedBox(width: AppSizer.sp4),
                  Icon(
                    Icons.chevron_right,
                    size: AppSizer.sp24,
                    color: CustomColors.textSecondary,
                  ),
                ],
              ],
            ),
            SizedBox(height: AppSizer.sp8),
          ],
          SizedBox(
            height: widget.height,
            child: _buildTextField(context),
          ),
          _errorWidget(context),
          SizedBox(height: widget.marginBottom),
        ],
      ),
    );
  }
}
