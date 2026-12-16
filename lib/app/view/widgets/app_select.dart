import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../l10n/l10n.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import 'form_fields.dart';

/// A single-choice select (shadcn_ui [ShadSelect]), used in place of
/// Material's `DropdownButtonFormField`. Wrap it in [LabeledField] for a
/// label above, like the text fields.
///
/// It is controlled: it always shows [value], so a parent that changes or
/// clears it is reflected. A null [onChanged] disables it. Lists longer than
/// [searchThreshold] open a search dialog instead of the inline list.
class AppSelect<T> extends StatefulWidget {
  const AppSelect({
    required this.options,
    required this.value,
    required this.labelOf,
    required this.onChanged,
    this.placeholder,
    this.searchThreshold = 8,
    super.key,
  });

  final List<T> options;
  final T? value;
  final String Function(T) labelOf;
  final ValueChanged<T>? onChanged;
  final String? placeholder;
  final int searchThreshold;

  @override
  State<AppSelect<T>> createState() => _AppSelectState<T>();
}

class _AppSelectState<T> extends State<AppSelect<T>> {
  late final _controller = ShadSelectController<T>(initialValue: _selected);

  Set<T> get _selected => {if (widget.value case final T v) v};

  @override
  void didUpdateWidget(covariant AppSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) _controller.value = _selected;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Long lists pick in a dialog rather than the inline popover: the
  /// popover opens below the field and ignores the keyboard, so its search
  /// box ends up hidden behind it. The dialog moves above the keyboard.
  Future<void> _openSearchDialog() async {
    FocusScope.of(context).unfocus();
    final picked = await showShadDialog<(T,)>(
      context: context,
      builder: (_) => _SearchPickerDialog<T>(
        options: widget.options,
        value: widget.value,
        labelOf: widget.labelOf,
      ),
    );
    if (picked != null && mounted) widget.onChanged?.call(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    final style = appFieldTextStyle(context);
    final enabled = widget.onChanged != null;
    final searchable = widget.options.length > widget.searchThreshold;
    Widget selected(BuildContext context, T v) => Text(
          widget.labelOf(v),
          overflow: TextOverflow.ellipsis,
          style: enabled ? style : style?.copyWith(color: CustomColors.textDisabled),
        );
    final placeholder = widget.placeholder == null
        ? null
        : Text(widget.placeholder!, style: style?.copyWith(color: CustomColors.textDisabled));

    // ShadSelect fills a tight-width parent (LabeledField, Expanded), and its
    // popover matches the trigger's width. With onPressed set it opens the
    // search dialog instead of the popover.
    final select = ShadSelect<T>(
      controller: _controller,
      enabled: enabled,
      padding: EdgeInsets.symmetric(horizontal: AppSizer.sp12, vertical: AppSizer.sp12),
      decoration: ShadDecoration(color: enabled ? Colors.white : CustomColors.grey10),
      placeholder: placeholder,
      selectedOptionBuilder: selected,
      onPressed: searchable && enabled ? _openSearchDialog : null,
      onChanged: (v) {
        if (v != null) widget.onChanged?.call(v);
      },
      options: [
        for (final o in widget.options)
          ShadOption<T>(
            value: o,
            child: Text(widget.labelOf(o), overflow: TextOverflow.ellipsis, style: style),
          ),
      ],
    );
    return _FixedIntrinsics(height: AppSizer.sp48, child: select);
  }
}

/// Search box above a filtered list; pops `(option,)` when one is tapped.
class _SearchPickerDialog<T> extends StatefulWidget {
  const _SearchPickerDialog({required this.options, required this.value, required this.labelOf});

  final List<T> options;
  final T? value;
  final String Function(T) labelOf;

  @override
  State<_SearchPickerDialog<T>> createState() => _SearchPickerDialogState<T>();
}

class _SearchPickerDialogState<T> extends State<_SearchPickerDialog<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = appFieldTextStyle(context);
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final o in widget.options)
        if (query.isEmpty || widget.labelOf(o).toLowerCase().contains(query)) o,
    ];
    // The dialog sits above the keyboard; the list takes what height is left.
    final media = MediaQuery.of(context);
    final listHeight = (media.size.height - media.viewInsets.bottom - media.padding.vertical) * 0.5;

    return ShadDialog(
      constraints: BoxConstraints(maxWidth: AppSizer.sp100 * 5),
      // The default close button is pinned to the corner, out of line with
      // the search box; the header row below has its own, centred on it.
      closeIcon: const SizedBox.shrink(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: ShadInput(
                autofocus: true,
                placeholder: Text(l10n.searchHint),
                leading: const Icon(Icons.search, size: 18, color: CustomColors.iconDefault),
                onChanged: (q) => setState(() => _query = q),
              ),
            ),
            SizedBox(width: AppSizer.sp8),
            ShadIconButton.ghost(
              icon: const Icon(Icons.close, size: 20, color: CustomColors.iconDefault),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ]),
          SizedBox(height: AppSizer.sp8),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: listHeight.clamp(AppSizer.sp100, double.infinity)),
            child: shown.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(AppSizer.sp16),
                    child: Text(l10n.noResults,
                        textAlign: TextAlign.center, style: style?.copyWith(color: CustomColors.textSecondary)),
                  )
                // ShadDialog has no Material, which the rows' ink needs.
                : Material(
                    type: MaterialType.transparency,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final o = shown[i];
                        final isSelected = o == widget.value;
                        return InkWell(
                          borderRadius: BorderRadius.circular(AppSizer.sp8),
                          onTap: () => Navigator.of(context).pop((o,)),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: AppSizer.sp12, vertical: AppSizer.sp12),
                            decoration: BoxDecoration(
                              color: isSelected ? CustomColors.surfaceHovered : null,
                              borderRadius: BorderRadius.circular(AppSizer.sp8),
                            ),
                            child: Row(children: [
                              Expanded(
                                child: Text(widget.labelOf(o), overflow: TextOverflow.ellipsis, style: style),
                              ),
                              if (isSelected)
                                const Icon(Icons.check, size: 18, color: CustomColors.actionPrimaryDefault),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Answers intrinsic-size queries itself instead of asking [child].
///
/// ShadSelect lays out through a LayoutBuilder, which cannot report an
/// intrinsic size, and AlertDialog measures its content's intrinsic width.
/// This reports no preferred width (the dialog's other content decides it)
/// and the field's [height]; normal layout is passed straight through.
class _FixedIntrinsics extends SingleChildRenderObjectWidget {
  const _FixedIntrinsics({required this.height, required super.child});

  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFixedIntrinsics(height);

  @override
  void updateRenderObject(BuildContext context, _RenderFixedIntrinsics renderObject) => renderObject.height = height;
}

class _RenderFixedIntrinsics extends RenderProxyBox {
  _RenderFixedIntrinsics(this._height);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;
}
