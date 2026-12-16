import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:upsi_accounting/app/utils/constant.dart';
import 'package:upsi_accounting/app/view/widgets/expanded_button.dart';
import 'package:upsi_accounting/l10n/l10n.dart';

/// The one alert used for every dialog in the app.
///
/// Layout: title bar (title + optional close icon) / divider / body / divider /
/// action buttons. The body is any mix of [icon], [errorText], [description],
/// [description2], a custom [content] widget (forms, pickers, chips…) and an
/// optional agreement checkbox ([checkboxLabel]) that must be ticked before
/// confirm is enabled.
///
/// The default buttons pop a result, so simple confirms need no callbacks:
///
/// ```dart
/// final ok = await AppAlertDialog.show<bool>(
///   context,
///   AppAlertDialog(
///     title: l10n.removeMemberTitle(email),
///     description: l10n.removeMemberMessage,
///     confirmButtonText: l10n.actionRemoveMember,
///     confirmButtonTheme: ExpandedButtonTheme.error,
///   ),
/// );
/// if (ok == true) ...
/// ```
///
/// - Confirm: calls [onConfirmPressed], or pops `true` when it is null.
/// - Cancel: calls [onCancelPressed], or pops `null` when it is null (safe
///   for any result type).
/// - Close icon: pops `null`.
/// - [actions] replaces the default buttons: one or two sit side by side,
///   three or more stack. Pass `const []` for no button bar (pickers).
/// - Live state (chips, validation, save errors)? Build it inside a
///   `StatefulBuilder` and drive [content], [confirmEnabled], [errorText]
///   and [isLoading] from there.
class AppAlertDialog extends StatefulWidget {
  const AppAlertDialog({
    super.key,
    required this.title,
    this.titleAlignment = TextAlign.start,
    this.showCloseButton = true,
    this.icon,
    this.errorText,
    this.description,
    this.description2,
    this.descriptionAlignment = TextAlign.start,
    this.content,
    this.scrollable = true,
    this.minWidth = 300,
    this.maxWidth = 480,
    this.checkboxLabel,
    this.confirmButtonText,
    this.onConfirmPressed,
    this.confirmButtonTheme = ExpandedButtonTheme.primary,
    this.confirmEnabled = true,
    this.isLoading = false,
    this.showCancelButton = true,
    this.cancelButtonText,
    this.onCancelPressed,
    this.cancelButtonTheme = ExpandedButtonTheme.normal,
    this.actions,
  });

  // Header
  final String title;
  final TextAlign titleAlignment;
  final bool showCloseButton;

  // Body
  /// Shown centred above everything else (e.g. a success tick).
  final Widget? icon;

  /// Shown in a red box at the top of the body, e.g. a failed save.
  final String? errorText;
  final String? description;
  final String? description2;
  final TextAlign descriptionAlignment;
  final Widget? content;

  /// Scrolls the body only; the header and buttons stay pinned.
  final bool scrollable;
  final double minWidth;
  final double maxWidth;

  /// When set, shows a checkbox under the body; confirm stays disabled
  /// until it is ticked (e.g. "I agree to the terms").
  final String? checkboxLabel;

  // Confirm button
  final String? confirmButtonText;
  final VoidCallback? onConfirmPressed;
  final ExpandedButtonTheme confirmButtonTheme;
  final bool confirmEnabled;

  /// Spinner on confirm; both buttons and the close icon are disabled.
  final bool isLoading;

  // Cancel button
  final bool showCancelButton;
  final String? cancelButtonText;
  final VoidCallback? onCancelPressed;
  final ExpandedButtonTheme cancelButtonTheme;

  /// Replaces the default cancel/confirm buttons.
  final List<Widget>? actions;

  static Future<T?> show<T>(
    BuildContext context,
    Widget dialog, {
    bool barrierDismissible = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => dialog,
    );
  }

  @override
  State<AppAlertDialog> createState() => _AppAlertDialogState();
}

class _AppAlertDialogState extends State<AppAlertDialog> {
  bool _checked = false;

  bool get _canConfirm =>
      !widget.isLoading &&
      widget.confirmEnabled &&
      (widget.checkboxLabel == null || _checked);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showActions = widget.actions == null || widget.actions!.isNotEmpty;

    return AlertDialog(
      backgroundColor: CustomColors.baseSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      // Not AlertDialog.scrollable: that scrolls the title with the body.
      // Only the body scrolls (below); header and buttons stay pinned.
      scrollable: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.sp),
      ),
      insetPadding: EdgeInsets.symmetric(horizontal: 12.sp, vertical: 24.sp),
      titlePadding: EdgeInsets.zero,
      title: _buildHeader(theme),
      contentPadding: EdgeInsets.zero,
      contentTextStyle: theme.textTheme.bodyMedium?.copyWith(
        color: CustomColors.grey50,
        letterSpacing: 0,
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minWidth,
          maxWidth: widget.maxWidth,
        ),
        child: widget.scrollable
            ? SingleChildScrollView(child: _buildBody(theme))
            : _buildBody(theme),
      ),
      actionsPadding: EdgeInsets.zero,
      actions: showActions ? [_buildActions()] : null,
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final close = widget.showCloseButton;
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: CustomColors.borderDefaultSub, width: 1),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        16.sp,
        close ? 8.sp : 18.sp,
        close ? 4.sp : 16.sp,
        close ? 8.sp : 18.sp,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.title,
              textAlign: widget.titleAlignment,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                color: CustomColors.textDefault,
                letterSpacing: 0,
              ),
            ),
          ),
          if (close)
            IconButton(
              onPressed:
                  widget.isLoading ? null : () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, color: CustomColors.iconsGrey),
              splashRadius: 20,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            ),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    final error = widget.errorText;
    final children = <Widget>[
      if (widget.icon != null) Center(child: widget.icon!),
      if (error != null)
        Container(
          padding: EdgeInsets.all(12.sp),
          decoration: BoxDecoration(
            color: CustomColors.surfaceCriticalSubdued,
            borderRadius: BorderRadius.circular(8.sp),
            border: Border.all(color: CustomColors.lightRedBorder),
          ),
          child:
              Text(error, style: const TextStyle(color: CustomColors.textCritcal)),
        ),
      if (widget.description != null)
        Text(widget.description!, textAlign: widget.descriptionAlignment),
      if (widget.description2 != null)
        Text(widget.description2!, textAlign: widget.descriptionAlignment),
      if (widget.content != null) widget.content!,
      if (widget.checkboxLabel != null)
        CheckboxListTile(
          value: _checked,
          onChanged: widget.isLoading
              ? null
              : (v) => setState(() => _checked = v ?? false),
          title: Text(
            widget.checkboxLabel!,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: CustomColors.textDefault),
          ),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
    ];
    if (children.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.all(16.sp),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: 12.sp),
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _buildActions() {
    final l10n = context.l10n;
    final buttons = widget.actions ??
        [
          if (widget.showCancelButton)
            ExpandedButton(
              showBorder: true,
              fontSize: 16.sp,
              height: 48.h,
              theme: widget.cancelButtonTheme,
              disable: widget.isLoading,
              title: widget.cancelButtonText ?? l10n.actionCancel,
              onPressed:
                  widget.onCancelPressed ?? () => Navigator.of(context).pop(),
            ),
          if (widget.isLoading)
            ExpandedButtonWithLoading(
              fontSize: 16.sp,
              height: 48.h,
              theme: widget.confirmButtonTheme,
              disable: true,
              isLoading: true,
              title: widget.confirmButtonText ?? l10n.actionConfirm,
            )
          else
            ExpandedButton(
              fontSize: 16.sp,
              height: 48.h,
              theme: _canConfirm
                  ? widget.confirmButtonTheme
                  : ExpandedButtonTheme.disable,
              disable: !_canConfirm,
              title: widget.confirmButtonText ?? l10n.actionConfirm,
              onPressed: widget.onConfirmPressed ??
                  () => Navigator.of(context).pop(true),
            ),
        ];

    final Widget layout = buttons.length <= 2
        ? Row(
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) SizedBox(width: 12.w),
                Expanded(child: buttons[i]),
              ],
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) SizedBox(height: 8.sp),
                buttons[i],
              ],
            ],
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(
            height: 1, thickness: 1, color: CustomColors.borderDefaultSub),
        Padding(padding: EdgeInsets.all(16.sp), child: layout),
      ],
    );
  }
}
