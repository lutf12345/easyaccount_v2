import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import 'field_label.dart';

/// Input decoration for non-text inputs (dropdowns, pickers). The theme's
/// default has no horizontal padding, which makes outlined text touch the
/// border. It has no label: wrap the input in [LabeledField] so it is
/// labelled above, like `CustomTextFormField`.
InputDecoration appInputDecoration({
  String? hint,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) =>
    InputDecoration(
      hintText: hint,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: EdgeInsets.symmetric(
          horizontal: AppSizer.sp12, vertical: AppSizer.sp14),
    );

/// Text style for dropdown values, matching `CustomTextFormField`'s input
/// text. Without it [DropdownButtonFormField] falls back to `titleMedium`,
/// which renders much larger than the text fields beside it.
TextStyle? appFieldTextStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: AppSizer.sp16,
          color: CustomColors.textDefault,
        );

/// Label style for [ChoiceChip]/[FilterChip]: bold when [selected].
TextStyle? chipLabelStyle(BuildContext context, {required bool selected}) =>
    Theme.of(context).textTheme.labelSmall?.copyWith(
          color: CustomColors.textDefault,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
        );

/// A [FieldLabel] above [child], matching `CustomTextFormField`'s layout.
class LabeledField extends StatelessWidget {
  const LabeledField(
    this.title, {
    required this.child,
    this.isRequired = false,
    this.showOptional = false,
    this.marginBottom,
    super.key,
  });

  final String title;
  final Widget child;
  final bool isRequired;
  final bool showOptional;

  /// Defaults to `CustomTextFormField`'s 16.
  final double? marginBottom;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FieldLabel(title, isRequired: isRequired, showOptional: showOptional),
          SizedBox(height: AppSizer.sp8),
          child,
          SizedBox(height: marginBottom ?? 16),
        ],
      );
}

/// Form validators returning localized messages.
class Validators {
  Validators._();

  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Same rule as the `accounts.code` check constraint.
  static final RegExp accountCode = RegExp(r'^[0-9A-Za-z.\-]{1,20}$');

  static const int minPasswordLength = 8;

  static FormFieldValidator<String> required(BuildContext context) => (v) =>
      (v == null || v.trim().isEmpty) ? context.l10n.validationRequired : null;

  static FormFieldValidator<String> email(BuildContext context) => (v) {
        final value = v?.trim() ?? '';
        if (value.isEmpty) return context.l10n.validationRequired;
        return _email.hasMatch(value) ? null : context.l10n.validationEmail;
      };

  static FormFieldValidator<String> password(BuildContext context) => (v) {
        final value = v ?? '';
        if (value.isEmpty) return context.l10n.validationRequired;
        return value.length < minPasswordLength
            ? context.l10n.validationPasswordLength
            : null;
      };

  static FormFieldValidator<String> code(BuildContext context) => (v) {
        final value = v?.trim() ?? '';
        if (value.isEmpty) return context.l10n.validationRequired;
        return accountCode.hasMatch(value)
            ? null
            : context.l10n.validationAccountCode;
      };
}

/// Full-width primary button that shows a spinner while [isBusy].
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.isBusy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: AppSizer.sp48,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: CustomColors.actionPrimaryDefault,
            foregroundColor: CustomColors.baseSurface,
            disabledBackgroundColor: CustomColors.actionPrimaryDisabled,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSizer.sp8)),
            textStyle:
                TextStyle(fontSize: AppSizer.sp16, fontWeight: FontWeight.w700),
          ),
          onPressed: isBusy ? null : onPressed,
          child: isBusy
              ? SizedBox.square(
                  dimension: AppSizer.sp20,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: CustomColors.actionPrimaryDefault,
                  ),
                )
              : Text(label),
        ),
      );
}

/// Centered, width-capped card used by the login, register and setup pages.
class AuthCard extends StatelessWidget {
  const AuthCard({
    required this.title,
    required this.subtitle,
    required this.child,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(AppSizer.sp16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(AppSizer.sp24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  SizedBox(height: AppSizer.sp4),
                  Text(
                    subtitle,
                    style: textTheme.labelMedium
                        ?.copyWith(color: CustomColors.textSecondary),
                  ),
                  SizedBox(height: AppSizer.sp24),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
