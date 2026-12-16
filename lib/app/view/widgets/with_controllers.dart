import 'package:flutter/widgets.dart';

/// Owns text controllers for a dialog's whole life, closing animation
/// included. Disposing a controller right after `showDialog` returns breaks
/// the fields still animating out.
class WithControllers extends StatefulWidget {
  const WithControllers({required this.initial, required this.builder, super.key});

  /// One controller per initial text.
  final List<String> initial;
  final Widget Function(BuildContext context, List<TextEditingController> controllers) builder;

  @override
  State<WithControllers> createState() => _WithControllersState();
}

class _WithControllersState extends State<WithControllers> {
  late final List<TextEditingController> _controllers = [
    for (final text in widget.initial) TextEditingController(text: text),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controllers);
}
