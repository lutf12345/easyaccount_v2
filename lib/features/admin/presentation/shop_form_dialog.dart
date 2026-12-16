import 'package:flutter/material.dart';

import '../domain/shop_registration.dart';

/// Owner and shop details. Used by new users on the sign-in page and by the
/// admin. Closes with the saved registration.
class ShopFormDialog extends StatefulWidget {
  const ShopFormDialog({
    super.key,
    required this.title,
    required this.intro,
    required this.submitLabel,
    required this.onSubmit,
  });

  final String title;
  final String intro;
  final String submitLabel;
  final Future<ShopRegistration> Function(ShopApplication application) onSubmit;

  @override
  State<ShopFormDialog> createState() => _ShopFormDialogState();
}

class _ShopFormDialogState extends State<ShopFormDialog> {
  final _fields = {
    for (final k in ['ownerName', 'email', 'phone', 'shopName', 'registrationNo', 'address'])
      k: TextEditingController(),
  };
  var _errors = const <String, String>{};
  String? _failure;
  var _busy = false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final application = ShopApplication(
      ownerName: _fields['ownerName']!.text,
      email: _fields['email']!.text,
      phone: _fields['phone']!.text,
      shopName: _fields['shopName']!.text,
      registrationNo: _fields['registrationNo']!.text,
      address: _fields['address']!.text,
    );
    final errors = application.validate();
    setState(() {
      _errors = errors;
      _failure = null;
      _busy = errors.isEmpty;
    });
    if (errors.isNotEmpty) return;
    try {
      final saved = await widget.onSubmit(application);
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _failure = '$e';
          _busy = false;
        });
      }
    }
  }

  Widget _field(String key, String label, {TextInputType? type, int maxLines = 1}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          key: ValueKey('shop-$key'),
          controller: _fields[key],
          keyboardType: type,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, errorText: _errors[key]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.intro),
              _field('ownerName', 'Owner name', type: TextInputType.name),
              _field('email', 'Email', type: TextInputType.emailAddress),
              _field('phone', 'Phone', type: TextInputType.phone),
              _field('shopName', 'Shop name'),
              _field('registrationNo', 'SSM registration no. (optional)'),
              _field('address', 'Shop address (optional)', maxLines: 2),
              if (_failure != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_failure!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
            key: const ValueKey('shop-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(widget.submitLabel)),
      ],
    );
  }
}
