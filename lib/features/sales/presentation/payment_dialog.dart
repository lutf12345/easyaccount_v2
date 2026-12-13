import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/money/money.dart';
import '../application/pos_providers.dart';
import '../domain/sale.dart';
import '../domain/sale_calculator.dart';

/// Takes payment for the cart. Pops with the completed [Sale].
class PaymentDialog extends ConsumerStatefulWidget {
  const PaymentDialog({super.key});

  @override
  ConsumerState<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends ConsumerState<PaymentDialog> {
  /// One key per checkout, so a double tap or retry never charges twice.
  final _idempotencyKey = const Uuid().v4();
  final _cash = TextEditingController();
  var _method = PaymentMethod.cash;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _cash.dispose();
    super.dispose();
  }

  Future<void> _complete(Money? tendered, Money expectedTotal) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sale = await ref.read(salesServiceProvider).completeSale(
            actor: ref.read(sessionProvider)!,
            items: ref.read(cartProvider).items,
            method: _method,
            tendered: tendered,
            discount: ref.read(cartProvider).discount,
            expectedTotal: expectedTotal,
            idempotencyKey: _idempotencyKey,
          );
      if (mounted) Navigator.pop(context, sale);
    } on SaleException catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Something went wrong: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final t = totalsFor(cart, ref.watch(taxSettingsProvider), method: _method).totals;
    final text = Theme.of(context).textTheme;
    if (t == null) {
      return AlertDialog(
        content: const Text('The cart is empty.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      );
    }
    final isCash = _method == PaymentMethod.cash;
    final tendered = Money.tryParse(_cash.text);
    final enough = tendered != null && tendered.rounded() == tendered && tendered >= t.total;
    final canComplete = !_busy && (!isCash || enough);

    return AlertDialog(
      title: const Text('Take payment'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Amount due', style: text.labelLarge?.copyWith(color: BBColors.muted)),
              Text(t.total.format(),
                  style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (!t.roundingAdjustment.isZero)
                Text('Includes ${t.roundingAdjustment.format()} cash rounding',
                    style: text.bodySmall?.copyWith(color: BBColors.muted)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in PaymentMethod.values)
                  ChoiceChip(
                    label: Text(m.label),
                    selected: _method == m,
                    onSelected: _busy ? null : (_) => setState(() => _method = m),
                  ),
              ]),
              if (isCash) ...[
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('cash-received'),
                  controller: _cash,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Cash received (RM)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final v in _quickAmounts(t.total))
                    ActionChip(
                      label: Text(v.format()),
                      onPressed: () => setState(() => _cash.text = v.toApi()),
                    ),
                ]),
                const SizedBox(height: 12),
                Text(
                  enough
                      ? 'Change ${(tendered - t.total).format()}'
                      : 'Enter at least ${t.total.format()}',
                  style: text.titleMedium?.copyWith(
                      color: enough ? BBColors.success : BBColors.muted,
                      fontWeight: FontWeight.w600),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: BBColors.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          key: const ValueKey('complete-sale'),
          onPressed: canComplete ? () => _complete(isCash ? tendered : null, t.total) : null,
          child: const Text('Complete sale'),
        ),
      ],
    );
  }

  /// Exact amount, then the next RM 10, RM 50 and RM 100 notes above it.
  static List<Money> _quickAmounts(Money due) {
    final out = <Money>[due];
    for (final note in [10, 50, 100]) {
      final whole = (due.value / Money.parse('$note').value).ceil().toInt() * note;
      final m = Money.parse('$whole');
      if (m > due && !out.contains(m)) out.add(m);
    }
    return out;
  }
}
