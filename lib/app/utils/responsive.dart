import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';

/// Screen-size helpers shared by every page.
///
/// Fonts and spacing scale through [AppSizer] (`.sp`); layout switches between
/// phone and tablet arrangements through [WindowSize].
abstract final class Responsive {
  /// The phone design draft every `AppSizer` value is written against.
  static const Size designSize = Size(375, 812);

  /// Bounds for the `.sp` scale factor. Without the upper bound, a 1024dp-wide
  /// tablet would render a 16sp label at ~44px.
  static const double minScale = 0.9;
  static const double maxScale = 1.3;

  /// `.sp` resolver for [ScreenUtilPlusInit].
  ///
  /// Scales by the **shortest** screen side, so the factor is identical in
  /// portrait and landscape. That matters because `AppSizer` values are
  /// `static final` and computed once: an orientation-dependent factor would
  /// freeze at whichever orientation the app launched in.
  static double fontSizeResolver(num size, ScreenUtilPlus su) {
    final shortest = math.min(su.screenWidth, su.screenHeight);
    final scale = (shortest / designSize.width).clamp(minScale, maxScale);
    return size * scale;
  }

  /// Widest a single column of content should get on large screens.
  static const double maxContentWidth = 720;
}

/// Material 3 window size classes, by available width.
enum WindowSize {
  /// Phones in portrait (< 600dp).
  compact,

  /// Small tablets, tablets in portrait, phones in landscape (600–899dp).
  medium,

  /// Tablets in landscape, desktops (>= 900dp).
  expanded;

  static WindowSize fromWidth(double width) {
    if (width >= 900) return WindowSize.expanded;
    if (width >= 600) return WindowSize.medium;
    return WindowSize.compact;
  }

  static WindowSize of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  bool get isCompact => this == WindowSize.compact;
  bool get isExpanded => this == WindowSize.expanded;
}

/// Centers [child] and caps its width so lines don't stretch across a tablet.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    required this.child,
    this.maxWidth = Responsive.maxContentWidth,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}
