import 'package:flutter/material.dart';
import 'package:upsi_accounting/app/utils/constant.dart';

class ExpandedButton extends StatefulWidget {
  const ExpandedButton(
      {super.key,
      required this.title,
      this.onPressed,
      this.theme = ExpandedButtonTheme.primary,
      this.showBorder,
      this.backgroundColor,
      this.borderColor,
      this.padding,
      this.height,
      this.width,
      this.disable = false,
      this.fontSize});

  final String title;
  final VoidCallback? onPressed;
  final ExpandedButtonTheme? theme;
  final bool? showBorder;
  final Color? backgroundColor;
  final Color? borderColor;
  final EdgeInsets? padding;
  final double? height;
  final double? width;
  final bool disable;
  final double? fontSize;

  @override
  State<ExpandedButton> createState() => _ExpandedButtonState();
}

class _ExpandedButtonState extends State<ExpandedButton>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _controller.dispose();
    super.dispose();
  }

  Color getBackgroundColor(BuildContext context) {
    if (widget.backgroundColor != null) {
      return widget.backgroundColor!;
    }
    switch (widget.theme) {
      case ExpandedButtonTheme.primary:
        return widget.disable
            ? CustomColors.disabledButton
            : Theme.of(context).primaryColor;
      case ExpandedButtonTheme.secondary:
        return CustomColors.bgColor;
      case ExpandedButtonTheme.cancel:
      case ExpandedButtonTheme.blackBorder:
        return Colors.white;
      case ExpandedButtonTheme.buy:
        return CustomColors.deepSuccess;
      case ExpandedButtonTheme.sell:
        return widget.disable
            ? CustomColors.disabledButton
            : CustomColors.deepError;
      case ExpandedButtonTheme.logout:
        return CustomColors.bgColor;
      case ExpandedButtonTheme.error:
        return CustomColors.deepError;
      case ExpandedButtonTheme.disable:
        return CustomColors.disabledButton;
      case ExpandedButtonTheme.normal:
        return CustomColors.baseSurface;
      case ExpandedButtonTheme.noBackground:
        return CustomColors.baseBackground;
      case ExpandedButtonTheme.noBackgroundWhite:
        return CustomColors.baseSurface;
      case ExpandedButtonTheme.subduedBorder:
        return CustomColors.baseBackground;
      case ExpandedButtonTheme.notnow:
        return CustomColors.baseBackground;
      case ExpandedButtonTheme.warning:
        return Colors.white;
      case ExpandedButtonTheme.newNoBackground:
        return CustomColors.baseNewBgColor;
      case ExpandedButtonTheme.newPrimary:
        return (widget.disable)
            ? CustomColors.disabledButton
            : Theme.of(context).primaryColor;
      case ExpandedButtonTheme.subduedBorderWhiteBg:
        return Colors.white;
      default:
        return Theme.of(context).primaryColor;
    }
  }

  Color getTextColor(BuildContext context) {
    switch (widget.theme) {
      case ExpandedButtonTheme.primary:
        return widget.disable ? CustomColors.textDisabled : Colors.white;
      case ExpandedButtonTheme.buy:
      case ExpandedButtonTheme.sell:
        return widget.disable ? CustomColors.textDisabled : Colors.white;
      case ExpandedButtonTheme.secondary:
        return Theme.of(context).primaryColor;
      case ExpandedButtonTheme.cancel:
      case ExpandedButtonTheme.logout:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.blackBorder:
        return CustomColors.darkblack;
      case ExpandedButtonTheme.normal:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.noBackground:
        return CustomColors.actionPrimaryDefault;
      case ExpandedButtonTheme.noBackgroundWhite:
        return CustomColors.actionPrimaryDefault;
      case ExpandedButtonTheme.subduedBorder:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.notnow:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.warning:
        return CustomColors.deepError;
      case ExpandedButtonTheme.newNoBackground:
        return CustomColors.baseText;
      case ExpandedButtonTheme.newPrimary:
        return widget.disable ? CustomColors.textDisabled : Colors.white;
      case ExpandedButtonTheme.subduedBorderWhiteBg:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.disable:
        return CustomColors.textDisabled;
      default:
        return Colors.white;
    }
  }

  BorderSide getBorder(BuildContext context) {
    if (widget.showBorder == null) {
      return BorderSide.none;
    }
    if (widget.borderColor != null) {
      return BorderSide(color: widget.borderColor!);
    }
    switch (widget.theme) {
      case ExpandedButtonTheme.primary:
        return const BorderSide(color: Colors.white);
      case ExpandedButtonTheme.blackBorder:
        return const BorderSide(color: CustomColors.darkblack);
      case ExpandedButtonTheme.secondary:
        return BorderSide(color: Theme.of(context).primaryColor);
      case ExpandedButtonTheme.cancel:
        return const BorderSide(color: CustomColors.deepError);
      case ExpandedButtonTheme.logout:
        return const BorderSide(color: CustomColors.grey40);
      case ExpandedButtonTheme.normal:
        return const BorderSide(color: CustomColors.borderDefault);
      case ExpandedButtonTheme.subduedBorder:
        return const BorderSide(color: CustomColors.borderDefaultSub);
      case ExpandedButtonTheme.notnow:
        return const BorderSide(color: CustomColors.borderDefaultSub);
      case ExpandedButtonTheme.warning:
        return const BorderSide(color: CustomColors.borderDefault);
      case ExpandedButtonTheme.newNoBackground:
        return const BorderSide(color: CustomColors.borderDefaultSub);
      case ExpandedButtonTheme.newPrimary:
        return const BorderSide(color: Colors.white);
      case ExpandedButtonTheme.subduedBorderWhiteBg:
        return const BorderSide(color: CustomColors.borderDefault);
      default:
        return BorderSide.none;
    }
  }

  WidgetStateProperty<EdgeInsetsGeometry?>? getPadding() {
    return widget.padding == null
        ? null
        : WidgetStateProperty.all(widget.padding);
  }

  double getHeight() => widget.height ?? 50;
  double getWidth() => widget.width ?? double.infinity;

  Future<void> _handleTap() async {
    if (_isDisposed || widget.disable || widget.onPressed == null) return;

    // Press animation, then the action. Driven by the animation rather than
    // timers so nothing fires after dispose and widget tests can settle it.
    await _controller.forward();
    if (_isDisposed) return;
    await _controller.reverse();
    if (!_isDisposed && mounted) widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IgnorePointer(
      ignoring: widget.disable,
      child: GestureDetector(
        onTap: _handleTap,
        child: ScaleTransition(
          scale: Tween<double>(begin: 1.0, end: 0.95).animate(_controller),
          child: ElevatedButton(
            onPressed: null, // Still null since GestureDetector handles it
            style: ButtonStyle(
              padding: getPadding(),
              shadowColor: WidgetStateProperty.all(Colors.transparent),
              backgroundColor: WidgetStateProperty.all<Color>(
                getBackgroundColor(context),
              ),
              shape: WidgetStateProperty.all<RoundedRectangleBorder>(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: getBorder(context),
                ),
              ),
              minimumSize: WidgetStateProperty.all<Size>(
                Size(getWidth(), getHeight()),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.title,
                style: (widget.fontSize != null)
                    ? theme.textTheme.bodyMedium?.copyWith(
                        color: getTextColor(context), fontSize: widget.fontSize)
                    : theme.textTheme.bodyMedium?.copyWith(
                        color: getTextColor(context),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ExpandedButtonWithLoading extends StatefulWidget {
  const ExpandedButtonWithLoading(
      {super.key,
      required this.title,
      this.onPressed,
      this.theme = ExpandedButtonTheme.primary,
      this.showBorder,
      this.backgroundColor,
      this.borderColor,
      this.padding,
      this.height,
      this.width,
      this.disable = false,
      this.isLoading = false,
      this.fontSize});
  final String title;
  final VoidCallback? onPressed;
  final ExpandedButtonTheme? theme;
  final bool? showBorder;
  final Color? backgroundColor;
  final Color? borderColor;
  final EdgeInsets? padding;
  final double? height;
  final double? width;
  final bool disable;
  final bool isLoading;
  final double? fontSize;

  @override
  State<ExpandedButtonWithLoading> createState() =>
      _ExpandedButtonWithLoadingState();
}

class _ExpandedButtonWithLoadingState extends State<ExpandedButtonWithLoading>
    with TickerProviderStateMixin {
  Color getBackgroundColor(BuildContext context) {
    if (widget.backgroundColor != null) {
      return widget.backgroundColor!;
    }

    switch (widget.theme) {
      case ExpandedButtonTheme.primary:
        return widget.disable
            ? CustomColors.grey20
            : Theme.of(context).primaryColor;
      case ExpandedButtonTheme.secondary:
        return CustomColors.bgColor;
      case ExpandedButtonTheme.cancel:
      case ExpandedButtonTheme.blackBorder:
        return Colors.white;
      case ExpandedButtonTheme.buy:
        return CustomColors.deepSuccess;
      case ExpandedButtonTheme.sell:
        return CustomColors.deepError;
      case ExpandedButtonTheme.logout:
        return CustomColors.bgColor;
      case ExpandedButtonTheme.error:
        return CustomColors.deepError;
      case ExpandedButtonTheme.disable:
        return CustomColors.grey30;
      case ExpandedButtonTheme.normal:
        return CustomColors.baseSurface;
      case ExpandedButtonTheme.noBackground:
        return CustomColors.baseBackground;
      case ExpandedButtonTheme.noBackgroundWhite:
        return CustomColors.baseSurface;
      case ExpandedButtonTheme.subduedBorder:
        return CustomColors.baseBackground;
      case ExpandedButtonTheme.notnow:
        return CustomColors.baseBackground;

      default:
        return Theme.of(context).primaryColor;
    }
  }

  Color getTextColor(BuildContext context) {
    switch (widget.theme) {
      case ExpandedButtonTheme.primary:
        return widget.disable ? CustomColors.textDisabled : Colors.white;
      case ExpandedButtonTheme.buy:
      case ExpandedButtonTheme.sell:
        return widget.disable ? CustomColors.textDisabled : Colors.white;
      case ExpandedButtonTheme.secondary:
        return Theme.of(context).primaryColor;
      case ExpandedButtonTheme.cancel:
      case ExpandedButtonTheme.logout:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.blackBorder:
        return CustomColors.darkblack;
      case ExpandedButtonTheme.normal:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.noBackground:
        return CustomColors.actionPrimaryDefault;
      case ExpandedButtonTheme.noBackgroundWhite:
        return CustomColors.actionPrimaryDefault;
      case ExpandedButtonTheme.subduedBorder:
        return CustomColors.textDefault;
      case ExpandedButtonTheme.notnow:
        return CustomColors.textDefault;
      default:
        return Colors.white;
    }
  }

  BorderSide getBorder(BuildContext context) {
    if (widget.showBorder == null) {
      return BorderSide.none;
    }

    if (widget.borderColor != null) {
      return BorderSide(color: widget.borderColor!);
    }

    switch (widget.theme) {
      case ExpandedButtonTheme.primary:
        return const BorderSide(color: Colors.white);
      case ExpandedButtonTheme.blackBorder:
        return const BorderSide(color: CustomColors.darkblack);
      case ExpandedButtonTheme.secondary:
        return BorderSide(color: Theme.of(context).primaryColor);
      case ExpandedButtonTheme.cancel:
        return const BorderSide(color: CustomColors.deepError);
      case ExpandedButtonTheme.logout:
        return const BorderSide(color: CustomColors.grey40);
      case ExpandedButtonTheme.normal:
        return const BorderSide(color: CustomColors.borderDefault);
      case ExpandedButtonTheme.subduedBorder:
        return const BorderSide(color: CustomColors.borderDefaultSub);
      case ExpandedButtonTheme.notnow:
        return const BorderSide(color: CustomColors.borderDefaultSub);
      default:
        return BorderSide.none;
    }
  }

  WidgetStateProperty<EdgeInsetsGeometry?>? getPadding() {
    return widget.padding == null
        ? null
        : WidgetStateProperty.all(widget.padding);
  }

  double getHeight() {
    return widget.height ?? 50;
  }

  double getWidth() {
    return widget.width ?? double.infinity;
  }

  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _controller!.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IgnorePointer(
      ignoring: widget.disable,
      child: GestureDetector(
        onTap: () {
          _controller!.forward();
          Future.delayed(const Duration(milliseconds: 200), () {
            _controller!.reverse();
          });

          Future.delayed(const Duration(milliseconds: 100), () {
            widget.onPressed!();
          });
        },
        child: ScaleTransition(
          scale: Tween<double>(
            begin: 1.0,
            end: 0.95,
          ).animate(_controller!),
          child: ElevatedButton(
            onPressed: null,
            style: ButtonStyle(
              padding: getPadding(),
              shadowColor: WidgetStateProperty.all(Colors.transparent),
              backgroundColor: WidgetStateProperty.all<Color>(
                getBackgroundColor(context),
              ),
              shape: WidgetStateProperty.all<RoundedRectangleBorder>(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: getBorder(context),
                ),
              ),
              minimumSize: WidgetStateProperty.all<Size>(
                Size(getWidth(), getHeight()),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: widget.isLoading
                  ? const SizedBox(
                      width: 30,
                      height: 30,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        color: CustomColors.grey50,
                      ),
                    )
                  : Text(
                      widget.title,
                      style: (widget.fontSize != null)
                          ? theme.textTheme.bodyMedium?.copyWith(
                              color: getTextColor(context),
                              fontSize: widget.fontSize)
                          : theme.textTheme.bodyMedium?.copyWith(
                              color: getTextColor(context),
                            ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
