import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../domain/sale.dart';

/// On-screen receipt after a sale. Printing comes with the receipt
/// printer integration in a later phase.
class ReceiptDialog extends StatelessWidget {
  const ReceiptDialog({super.key, required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Receipt'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            SaleSummary(sale: sale),
            if (sale.stockShortages.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Stock ran short of ${sale.stockShortages.join(', ')}. The sale went through; '
                  'ask a manager to check the count.',
                  style: const TextStyle(color: BBColors.warning),
                ),
              ),
          ]),
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('New sale')),
      ],
    );
  }
}

/// Lines, totals and payment of a sale. Used on the receipt and the sale
/// detail page.
class SaleSummary extends StatelessWidget {
  const SaleSummary({super.key, required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final when = DateFormat('d MMM yyyy, h:mm a').format(sale.createdAt);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(sale.saleNo, style: text.titleMedium),
        Text('$when · ${sale.cashierName}',
            style: text.bodySmall?.copyWith(color: BBColors.muted)),
        const Divider(height: 24),
        for (final l in sale.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 32, child: Text('${l.quantity}×')),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.productName),
                  if (l.refundedQuantity > 0)
                    Text('${l.refundedQuantity} refunded',
                        style: text.bodySmall?.copyWith(color: BBColors.warning)),
                ]),
              ),
              Text(l.gross.format()),
            ]),
          ),
        const Divider(height: 24),
        SummaryRow('Subtotal', sale.subtotal.format()),
        if (!sale.discount.isZero) SummaryRow('Discount', '-${sale.discount.format()}'),
        if (!sale.tax.isZero)
          SummaryRow(sale.pricesIncludeTax ? 'SST (included)' : 'SST', sale.tax.format()),
        if (!sale.roundingAdjustment.isZero)
          SummaryRow('Rounding', sale.roundingAdjustment.format()),
        SummaryRow('Total', sale.total.format(), bold: true),
        const SizedBox(height: 8),
        SummaryRow('Paid by', sale.paymentMethod.label),
        if (!sale.change.isZero || sale.tendered != sale.total) ...[
          SummaryRow('Cash received', sale.tendered.format()),
          SummaryRow('Change', sale.change.format(), bold: true),
        ],
      ],
    );
  }
}

class SummaryRow extends StatelessWidget {
  const SummaryRow(this.label, this.value, {super.key, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold ? const TextStyle(fontWeight: FontWeight.w700) : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: style)),
        Text(value, style: style),
      ]),
    );
  }
}
