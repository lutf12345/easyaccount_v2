import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';

class CustomPageRouteTwo<T> extends MaterialWithModalsPageRoute<T> {
  CustomPageRouteTwo({
    required super.builder,
    required this.customTransitionDuration,
    super.fullscreenDialog,
    super.settings,
  });

  final Duration customTransitionDuration;

  @override
  Duration get transitionDuration => customTransitionDuration;
}
