import 'package:flutter/material.dart';

/// A dialog with a form and one action. [onSubmit] returns a message to show
/// when done; any exception's `message` (or text) is shown in the dialog.
class FormDialog extends StatefulWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.action,
    required this.children,
    required this.onSubmit,
    this.width = 440,
  });

  final String title;
  final String action;
  final List<Widget> children;
  final Future<String> Function() onSubmit;
  final double width;

  @override
  State<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<FormDialog> {
  var _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await widget.onSubmit();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.pop(context);
      messenger?.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      final message = (e as dynamic).message;
      if (mounted) setState(() => _error = message is String ? message : '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: widget.width,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              ...widget.children,
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(widget.action)),
        ],
      );
}

/// Opens a [FormDialog] whose fields can rebuild (dropdowns, switches).
Future<void> showFormDialog(
  BuildContext context, {
  required String title,
  required String action,
  required List<Widget> Function(StateSetter setState) fields,
  required Future<String> Function() onSubmit,
  double width = 440,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => FormDialog(
          title: title,
          action: action,
          width: width,
          onSubmit: onSubmit,
          children: fields(setState),
        ),
      ),
    );
