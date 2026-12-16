import 'package:flutter/widgets.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';

class CustomPageRouteTwo<T> extends MaterialWithModalsPageRoute<T> {
  final Duration customTransitionDuration;
  final bool fullscreenDialog;

  CustomPageRouteTwo({
    required super.builder,
    required this.customTransitionDuration,
    this.fullscreenDialog = false,
    super.settings, // Add this parameter to accept route settings
  }) : super(
          fullscreenDialog:
              fullscreenDialog, // Pass the settings to the superclass
        );

  @override
  Duration get transitionDuration => customTransitionDuration;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
