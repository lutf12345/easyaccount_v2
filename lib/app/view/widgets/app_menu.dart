import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';

/// One entry in an [AppMenu]. [destructive] shows it in the critical colour.
class AppMenuItem<T> {
  const AppMenuItem(this.value, this.label, {this.destructive = false});

  final T value;
  final String label;
  final bool destructive;
}

/// An action menu (shadcn_ui [ShadContextMenu]), used in place of Material's
/// `PopupMenuButton`. Tapping the trigger opens it; picking an item closes it
/// and calls [onSelected].
///
/// The trigger is [child] (made tappable), or a ⋮ icon button when it is
/// omitted. [alignEnd] opens the menu leftwards from the trigger's right
/// edge, for triggers at the end of a row or app bar.
class AppMenu<T> extends StatefulWidget {
  const AppMenu({
    required this.items,
    required this.onSelected,
    this.child,
    this.icon,
    this.iconColor,
    this.enabled = true,
    this.alignEnd = true,
    super.key,
  });

  final List<AppMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final Widget? child;

  /// Icon of the default trigger; defaults to [Icons.more_vert].
  final IconData? icon;
  final Color? iconColor;
  final bool enabled;
  final bool alignEnd;

  @override
  State<AppMenu<T>> createState() => _AppMenuState<T>();
}

class _AppMenuState<T> extends State<AppMenu<T>> {
  final _controller = ShadContextMenuController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      fontSize: AppSizer.sp16,
      fontWeight: FontWeight.w400,
      color: CustomColors.textDefault,
    );
    final onTap = widget.enabled ? _controller.toggle : null;
    final trigger = widget.child == null
        ? IconButton(
            icon: Icon(widget.icon ?? Icons.more_vert, color: widget.iconColor ?? CustomColors.iconDefault),
            onPressed: onTap,
          )
        : InkWell(onTap: onTap, child: widget.child);
    return ShadContextMenu(
      controller: _controller,
      anchor: widget.alignEnd
          ? const ShadAnchor(childAlignment: Alignment.topRight, overlayAlignment: Alignment.bottomRight)
          : const ShadAnchor(),
      onTapOutside: (_) => _controller.hide(),
      items: [
        for (final item in widget.items)
          ShadContextMenuItem(
            height: AppSizer.sp40,
            textStyle: item.destructive ? textStyle.copyWith(color: CustomColors.textCritcal) : textStyle,
            onPressed: () {
              _controller.hide();
              widget.onSelected(item.value);
            },
            child: Text(item.label),
          ),
      ],
      child: trigger,
    );
  }
}
