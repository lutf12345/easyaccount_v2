import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/state_views.dart';
import '../application/pos_providers.dart';
import '../domain/sale.dart';
import 'receipt_dialog.dart';
import 'sales_history_view.dart';

/// One sale: what was sold, how it was paid, refunds, and the void and
/// refund actions.
class SaleDetailPage extends ConsumerWidget {
  const SaleDetailPage({super.key, required this.saleId});

  final String saleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(saleDetailProvider(saleId));
    final today = dateOnly(ref.watch(clockProvider)());
    return Scaffold(
      appBar: AppBar(title: const Text('Sale')),
      body: detail.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e'),
        data: (d) {
          final s = d.sale;
          final canVoid = s.status == SaleStatus.completed &&
              dateOnly(s.businessDate) == today &&
              s.amountRefunded == null;
          final canRefund =
              s.status == SaleStatus.completed || s.status == SaleStatus.partiallyRefunded;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(children: [SaleStatusChip(status: s.status)]),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SaleSummary(sale: s),
                    ),
                  ),
                  if (s.voidReason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Voided: ${s.voidReason}',
                          style: const TextStyle(color: BBColors.error)),
                    ),
                  if (d.refunds.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('Refunds', style: Theme.of(context).textTheme.titleMedium),
                    for (final r in d.refunds)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${r.refundNo} · ${r.amountPaid.format()}'),
                        subtitle: Text('${DateFormat('d MMM, h:mm a').format(r.createdAt)}'
                            ' · ${r.reason}'),
                      ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(spacing: 12, runSpacing: 8, children: [
                    if (canRefund)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.undo),
                        label: const Text('Refund'),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => _RefundDialog(sale: s),
                        ),
                      ),
                    if (canVoid)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: BBColors.error),
                        icon: const Icon(Icons.block),
                        label: const Text('Void sale'),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => _VoidDialog(sale: s),
                        ),
                      ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Reason, and an approver PIN when the user lacks the permission.
class _ApprovalFields extends StatelessWidget {
  const _ApprovalFields({
    required this.reason,
    required this.pin,
    required this.needsPin,
    required this.onChanged,
  });

  final TextEditingController reason;
  final TextEditingController pin;
  final bool needsPin;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(
        key: const ValueKey('reason'),
        controller: reason,
        decoration: const InputDecoration(labelText: 'Reason'),
        onChanged: (_) => onChanged(),
      ),
      if (needsPin) ...[
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('approver-pin'),
          controller: pin,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Manager or owner PIN',
            helperText: 'A manager or the owner must approve this.',
          ),
        ),
      ],
    ]);
  }
}

class _VoidDialog extends ConsumerStatefulWidget {
  const _VoidDialog({required this.sale});

  final Sale sale;

  @override
  ConsumerState<_VoidDialog> createState() => _VoidDialogState();
}

class _VoidDialogState extends ConsumerState<_VoidDialog> {
  final _key = const Uuid().v4();
  final _reason = TextEditingController();
  final _pin = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(salesServiceProvider).voidSale(
            actor: ref.read(sessionProvider)!,
            saleId: widget.sale.id,
            reason: _reason.text,
            approverPin: _pin.text,
            idempotencyKey: _key,
          );
      if (!mounted) return;
      Navigator.pop(context);
      showResultSnackBar(context, '${widget.sale.saleNo} voided.');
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
    final needsPin = !ref.watch(currentPermissionsProvider).contains(Permission.salesVoid);
    return AlertDialog(
      title: Text('Void ${widget.sale.saleNo}?'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('The sale is cancelled and ${widget.sale.total.format()} is reversed '
              'in the books. This cannot be undone.'),
          const SizedBox(height: 12),
          _ApprovalFields(
              reason: _reason, pin: _pin, needsPin: needsPin, onChanged: () => setState(() {})),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: BBColors.error)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const ValueKey('confirm-void'),
          style: FilledButton.styleFrom(backgroundColor: BBColors.error),
          onPressed: _busy || _reason.text.trim().isEmpty ? null : _submit,
          child: const Text('Void'),
        ),
      ],
    );
  }
}

class _RefundDialog extends ConsumerStatefulWidget {
  const _RefundDialog({required this.sale});

  final Sale sale;

  @override
  ConsumerState<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends ConsumerState<_RefundDialog> {
  final _key = const Uuid().v4();
  final _reason = TextEditingController();
  final _pin = TextEditingController();
  final _qty = <int, int>{};
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final refund = await ref.read(salesServiceProvider).refundSale(
            actor: ref.read(sessionProvider)!,
            saleId: widget.sale.id,
            quantities: Map.of(_qty),
            reason: _reason.text,
            approverPin: _pin.text,
            idempotencyKey: _key,
          );
      if (!mounted) return;
      Navigator.pop(context);
      showResultSnackBar(context, 'Refunded ${refund.amountPaid.format()}.');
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
    final needsPin = !ref.watch(currentPermissionsProvider).contains(Permission.salesRefund);
    final service = ref.watch(salesServiceProvider);
    // Quote against the latest copy of the sale, not the one the dialog opened with.
    final sale = ref.watch(saleDetailProvider(widget.sale.id)).value?.sale ?? widget.sale;
    Money? amount;
    String? quoteError;
    if (_qty.values.any((q) => q > 0)) {
      try {
        amount = service.quoteRefund(sale, _qty).amountPaid;
      } on SaleException catch (e) {
        quoteError = e.message;
      }
    }

    return AlertDialog(
      title: Text('Refund ${widget.sale.saleNo}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final l in sale.lines)
              if (l.remainingQuantity > 0)
                Row(children: [
                  Expanded(child: Text('${l.productName}\n${l.remainingQuantity} can be refunded')),
                  IconButton(
                    key: ValueKey('refund-remove-${l.lineNo}'),
                    tooltip: 'One less',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: (_qty[l.lineNo] ?? 0) > 0
                        ? () => setState(() => _qty[l.lineNo] = _qty[l.lineNo]! - 1)
                        : null,
                  ),
                  Text('${_qty[l.lineNo] ?? 0}'),
                  IconButton(
                    key: ValueKey('refund-add-${l.lineNo}'),
                    tooltip: 'One more',
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: (_qty[l.lineNo] ?? 0) < l.remainingQuantity
                        ? () => setState(() => _qty[l.lineNo] = (_qty[l.lineNo] ?? 0) + 1)
                        : null,
                  ),
                ]),
            const SizedBox(height: 12),
            _ApprovalFields(
                reason: _reason, pin: _pin, needsPin: needsPin, onChanged: () => setState(() {})),
            if ((_error ?? quoteError) != null) ...[
              const SizedBox(height: 12),
              Text((_error ?? quoteError)!, style: const TextStyle(color: BBColors.error)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const ValueKey('confirm-refund'),
          onPressed: _busy || amount == null || _reason.text.trim().isEmpty ? null : _submit,
          child: Text(amount == null ? 'Refund' : 'Refund ${amount.format()}'),
        ),
      ],
    );
  }
}
