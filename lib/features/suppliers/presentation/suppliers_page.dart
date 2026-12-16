import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/data_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/form_dialog.dart';
import '../../../core/ui/state_views.dart';
import '../../expenses/domain/expense.dart';
import '../../inventory/application/inventory_providers.dart';
import '../../inventory/application/inventory_service.dart';
import '../../inventory/domain/inventory.dart';
import '../domain/purchasing.dart';

final _day = DateFormat('d MMM yyyy');
String _key() => const Uuid().v4();

/// Rebuilds the page whenever purchasing data changes.
final _purchasingRevision = Provider.autoDispose<int>((ref) {
  ref.watch(demoDataProvider);
  return ref.watch(dataRevisionProvider);
});

/// Suppliers, purchase orders, receiving, invoices and payments (PRD 4.7).
class SuppliersPage extends ConsumerWidget {
  const SuppliersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_purchasingRevision);
    final ready = ref.watch(demoDataProvider);
    if (ready.isLoading) return const LoadingView();
    final ingredients = {for (final i in ref.watch(ingredientsProvider).value ?? const <Ingredient>[]) i.id: i};
    return DefaultTabController(
      length: 3,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const TabBar(tabs: [Tab(text: 'Suppliers'), Tab(text: 'Purchase orders'), Tab(text: 'Invoices')]),
        Expanded(
          child: TabBarView(children: [
            _SupplierList(),
            _OrderList(ingredients),
            _InvoiceList(),
          ]),
        ),
      ]),
    );
  }
}

TextField _field(TextEditingController c, String label, {Key? key, TextInputType? type}) => TextField(
      key: key,
      controller: c,
      keyboardType: type,
      decoration: InputDecoration(labelText: label),
    );

class _SupplierList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.read(purchasingServiceProvider);
    final suppliers = service.suppliers();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add supplier'),
          onPressed: () => _editSupplier(context, ref, null),
        ),
      ),
      for (final s in suppliers)
        ListTile(
          key: Key('supplier-${s.name}'),
          leading: const Icon(Icons.local_shipping_outlined),
          title: Text(s.name),
          subtitle: Text([
            if (s.contact.isNotEmpty) s.contact,
            if (s.phone.isNotEmpty) s.phone,
            'pays in ${s.termsDays} days',
            if (!s.isActive) 'inactive',
          ].join(' · ')),
          onTap: () => _editSupplier(context, ref, s),
        ),
    ]);
  }

  void _editSupplier(BuildContext context, WidgetRef ref, Supplier? s) {
    final name = TextEditingController(text: s?.name);
    final contact = TextEditingController(text: s?.contact);
    final phone = TextEditingController(text: s?.phone);
    final email = TextEditingController(text: s?.email);
    final terms = TextEditingController(text: '${s?.termsDays ?? 30}');
    var active = s?.isActive ?? true;
    showFormDialog(
      context,
      title: s == null ? 'Add supplier' : 'Edit ${s.name}',
      action: 'Save',
      fields: (setState) => [
        _field(name, 'Name', key: const Key('supplier-name')),
        _field(contact, 'Contact person'),
        _field(phone, 'Phone', type: TextInputType.phone),
        _field(email, 'Email', type: TextInputType.emailAddress),
        _field(terms, 'Payment terms (days)', key: const Key('supplier-terms'), type: TextInputType.number),
        SwitchListTile(title: const Text('Active'), value: active, onChanged: (v) => setState(() => active = v)),
      ],
      onSubmit: () async {
        await ref.read(purchasingServiceProvider).saveSupplier(
              actor: ref.read(sessionProvider)!,
              id: s?.id,
              name: name.text,
              contact: contact.text,
              phone: phone.text,
              email: email.text,
              termsDays: int.tryParse(terms.text.trim()) ?? -1,
              isActive: active,
            );
        return 'Supplier saved.';
      },
    );
  }
}

class _OrderList extends ConsumerWidget {
  const _OrderList(this.ingredients);
  final Map<String, Ingredient> ingredients;

  String _qty(Decimal q, String id) {
    final i = ingredients[id];
    return i == null ? formatQuantity(q) : '${formatQuantity(q)} ${i.baseUnit.symbol}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.read(purchasingServiceProvider);
    final orders = service.purchaseOrders();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('New purchase order'),
          onPressed: () => _newOrder(context, ref),
        ),
      ),
      if (orders.isEmpty) const EmptyView(title: 'No purchase orders yet', icon: Icons.assignment_outlined),
      for (final po in orders)
        Card(
          child: ExpansionTile(
            key: Key('po-${po.poNo}'),
            title: Text('PO-${po.poNo} · ${service.supplier(po.supplierId)?.name ?? ''}'),
            subtitle: Text('${_day.format(po.date)} · ${po.total.format()} · ${po.status.label}'
                '${po.uninvoiced > Money.zero ? ' · ${po.uninvoiced.format()} to invoice' : ''}'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              for (final l in po.lines)
                ListTile(
                  dense: true,
                  title: Text(ingredients[l.ingredientId]?.name ?? 'Item'),
                  subtitle: Text('Ordered ${_qty(l.quantity, l.ingredientId)} for ${l.total.format()} · '
                      'received ${_qty(l.received, l.ingredientId)}'),
                ),
              Wrap(spacing: 8, children: [
                if (po.status == PurchaseOrderStatus.ordered || po.status == PurchaseOrderStatus.partlyReceived)
                  OutlinedButton(onPressed: () => _receive(context, ref, po), child: const Text('Receive goods')),
                if (po.uninvoiced > Money.zero)
                  OutlinedButton(onPressed: () => _invoice(context, ref, po), child: const Text('Record invoice')),
                if (po.status == PurchaseOrderStatus.ordered)
                  TextButton(
                    onPressed: () async {
                      await service.cancelPurchaseOrder(actor: ref.read(sessionProvider)!, purchaseOrderId: po.id);
                    },
                    child: const Text('Cancel order'),
                  ),
              ]),
            ],
          ),
        ),
    ]);
  }

  void _newOrder(BuildContext context, WidgetRef ref) {
    final service = ref.read(purchasingServiceProvider);
    final suppliers = service.suppliers().where((s) => s.isActive).toList();
    final items = ingredients.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    String? supplierId = suppliers.firstOrNull?.id;
    final lines = [(id: ValueNotifier<String?>(null), qty: TextEditingController(), total: TextEditingController())];
    final key = _key();
    showFormDialog(
      context,
      title: 'New purchase order',
      action: 'Create order',
      width: 560,
      fields: (setState) => [
        DropdownButtonFormField<String>(
          key: const Key('po-supplier'),
          initialValue: supplierId,
          decoration: const InputDecoration(labelText: 'Supplier'),
          items: [for (final s in suppliers) DropdownMenuItem(value: s.id, child: Text(s.name))],
          onChanged: (v) => setState(() => supplierId = v),
        ),
        for (final (n, l) in lines.indexed)
          Row(children: [
            Expanded(
              flex: 4,
              child: DropdownButtonFormField<String>(
                key: Key('po-item-$n'),
                initialValue: l.id.value,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Item'),
                items: [for (final i in items) DropdownMenuItem(value: i.id, child: Text(i.name))],
                onChanged: (v) => setState(() => l.id.value = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: _field(l.qty,
                  'Qty (${l.id.value == null ? 'base units' : ingredients[l.id.value]!.baseUnit.symbol})',
                  key: Key('po-qty-$n'), type: TextInputType.number),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: _field(l.total, 'Price RM', key: Key('po-total-$n'), type: TextInputType.number)),
          ]),
        TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add item'),
          onPressed: () => setState(() => lines.add(
              (id: ValueNotifier<String?>(null), qty: TextEditingController(), total: TextEditingController()))),
        ),
      ],
      onSubmit: () async {
        final parsed = <({String ingredientId, Decimal quantity, Money total})>[];
        for (final l in lines) {
          if (l.id.value == null) continue;
          final qty = Decimal.tryParse(l.qty.text.trim());
          final total = Money.tryParse(l.total.text.trim());
          if (qty == null || total == null) throw const PurchasingException(PurchasingErrorCode.invalid, 'Enter a quantity and a price for each item.');
          parsed.add((ingredientId: l.id.value!, quantity: qty, total: total));
        }
        final po = await service.createPurchaseOrder(
            actor: ref.read(sessionProvider)!, supplierId: supplierId ?? '', lines: parsed, idempotencyKey: key);
        return 'PO-${po.poNo} created.';
      },
    );
  }

  void _receive(BuildContext context, WidgetRef ref, PurchaseOrder po) {
    final open = po.lines.where((l) => l.outstanding > Decimal.zero).toList();
    final qty = {for (final l in open) l.lineNo: TextEditingController(text: formatQuantity(l.outstanding))};
    final expiry = <int, DateTime>{};
    final key = _key();
    showFormDialog(
      context,
      title: 'Receive PO-${po.poNo}',
      action: 'Receive into stock',
      fields: (setState) => [
        for (final l in open) ...[
          _field(qty[l.lineNo]!, '${ingredients[l.ingredientId]?.name} (still to come ${_qty(l.outstanding, l.ingredientId)})',
              key: Key('receive-${l.lineNo}'), type: TextInputType.number),
          if (ingredients[l.ingredientId]?.tracksExpiry ?? false)
            TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text(expiry[l.lineNo] == null ? 'Set expiry date' : 'Expires ${_day.format(expiry[l.lineNo]!)}'),
              onPressed: () async {
                final today = dateOnly(ref.read(clockProvider)());
                final d = await showDatePicker(
                    context: context, firstDate: today, lastDate: DateTime(2100), initialDate: today.add(const Duration(days: 7)));
                if (d != null) setState(() => expiry[l.lineNo] = d);
              },
            ),
        ],
      ],
      onSubmit: () async {
        await ref.read(purchasingServiceProvider).receive(
              actor: ref.read(sessionProvider)!,
              purchaseOrderId: po.id,
              quantities: {for (final e in qty.entries) e.key: Decimal.tryParse(e.value.text.trim()) ?? Decimal.zero},
              expiryDates: expiry,
              idempotencyKey: key,
            );
        return 'Goods received into stock.';
      },
    );
  }

  void _invoice(BuildContext context, WidgetRef ref, PurchaseOrder po) {
    final reference = TextEditingController();
    final amount = TextEditingController(text: po.uninvoiced.format(symbol: false).replaceAll(',', ''));
    final key = _key();
    showFormDialog(
      context,
      title: 'Invoice for PO-${po.poNo}',
      action: 'Record invoice',
      fields: (_) => [
        Text('Covers goods received worth ${po.uninvoiced.format()}. A different amount goes to cost of goods sold.'),
        _field(reference, "Supplier's invoice number", key: const Key('invoice-ref')),
        _field(amount, 'Amount RM', key: const Key('invoice-amount'), type: TextInputType.number),
      ],
      onSubmit: () async {
        await ref.read(purchasingServiceProvider).recordInvoice(
              actor: ref.read(sessionProvider)!,
              purchaseOrderId: po.id,
              reference: reference.text,
              date: ref.read(clockProvider)(),
              amount: Money.tryParse(amount.text.trim()) ?? Money.zero,
              idempotencyKey: key,
            );
        return 'Invoice recorded.';
      },
    );
  }
}

class _InvoiceList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.read(purchasingServiceProvider);
    final today = ref.read(clockProvider)();
    final ageing = service.ageing(today);
    final invoices = service.invoices();
    const bold = TextStyle(fontWeight: FontWeight.w600);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Owed to suppliers: ${service.payablesOwed().format()}', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (ageing.isNotEmpty)
        Table(columnWidths: const {0: FlexColumnWidth(3)}, children: [
          const TableRow(children: [
            Text('Supplier', style: bold),
            Text('0–30 days', style: bold, textAlign: TextAlign.right),
            Text('31–60 days', style: bold, textAlign: TextAlign.right),
            Text('Over 60', style: bold, textAlign: TextAlign.right),
            Text('Total', style: bold, textAlign: TextAlign.right),
          ]),
          for (final r in ageing)
            TableRow(children: [
              Text(r.supplier.name),
              for (final m in [r.days0to30, r.days31to60, r.over60, r.total])
                Text(m.format(symbol: false), textAlign: TextAlign.right),
            ]),
        ]),
      const Divider(height: 32),
      if (invoices.isEmpty) const EmptyView(title: 'No supplier invoices yet', icon: Icons.receipt_outlined),
      for (final i in invoices)
        ListTile(
          key: Key('invoice-${i.reference}'),
          title: Text('${service.supplier(i.supplierId)?.name} · ${i.reference}'),
          subtitle: Text('${_day.format(i.date)} · due ${_day.format(i.dueDate)} · ${i.amount.format()}'
              '${i.isPaid ? ' · paid' : ' · ${i.outstanding.format()} unpaid'}'),
          trailing: i.isPaid
              ? const Icon(Icons.check_circle_outline)
              : OutlinedButton(onPressed: () => _pay(context, ref, i), child: const Text('Pay')),
        ),
    ]);
  }

  void _pay(BuildContext context, WidgetRef ref, SupplierInvoice i) {
    final amount = TextEditingController(text: i.outstanding.format(symbol: false).replaceAll(',', ''));
    var from = ExpensePaidFrom.bank;
    final key = _key();
    showFormDialog(
      context,
      title: 'Pay invoice ${i.reference}',
      action: 'Record payment',
      fields: (setState) => [
        _field(amount, 'Amount RM', key: const Key('pay-amount'), type: TextInputType.number),
        DropdownButtonFormField<ExpensePaidFrom>(
          initialValue: from,
          decoration: const InputDecoration(labelText: 'Paid from'),
          items: const [
            DropdownMenuItem(value: ExpensePaidFrom.bank, child: Text('Bank')),
            DropdownMenuItem(value: ExpensePaidFrom.cash, child: Text('Cash')),
          ],
          onChanged: (v) => setState(() => from = v!),
        ),
      ],
      onSubmit: () async {
        await ref.read(purchasingServiceProvider).pay(
              actor: ref.read(sessionProvider)!,
              invoiceId: i.id,
              amount: Money.tryParse(amount.text.trim()) ?? Money.zero,
              paidFrom: from,
              date: ref.read(clockProvider)(),
              idempotencyKey: key,
            );
        return 'Payment recorded.';
      },
    );
  }
}
