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
import '../application/receivables_service.dart';
import '../domain/receivables.dart';

final _day = DateFormat('d MMM yyyy');

TextField _field(TextEditingController c, String label, {Key? key, TextInputType? type}) =>
    TextField(key: key, controller: c, keyboardType: type, decoration: InputDecoration(labelText: label));

/// Customers who buy on credit, their invoices and payments (receivables).
class CustomersPage extends ConsumerWidget {
  const CustomersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dataRevisionProvider);
    if (ref.watch(demoDataProvider).isLoading) return const LoadingView();
    final service = ref.read(receivablesServiceProvider);
    final today = ref.read(clockProvider)();
    final ageing = service.ageing(today);
    const bold = TextStyle(fontWeight: FontWeight.w600);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, runSpacing: 8, children: [
        FilledButton.icon(
          icon: const Icon(Icons.post_add),
          label: const Text('New invoice'),
          onPressed: service.customers().isEmpty ? null : () => _newInvoice(context, ref),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Add customer'),
          onPressed: () => _editCustomer(context, ref, null),
        ),
      ]),
      const SizedBox(height: 16),
      Text('Owed by customers: ${service.receivablesOwed().format()}', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (ageing.isNotEmpty)
        Table(columnWidths: const {0: FlexColumnWidth(3)}, children: [
          const TableRow(children: [
            Text('Customer', style: bold),
            Text('Not due', style: bold, textAlign: TextAlign.right),
            Text('1–30 late', style: bold, textAlign: TextAlign.right),
            Text('31–60 late', style: bold, textAlign: TextAlign.right),
            Text('Over 60', style: bold, textAlign: TextAlign.right),
          ]),
          for (final r in ageing)
            TableRow(children: [
              Text(r.customer.name),
              for (final m in [r.notDue, r.overdue1to30, r.overdue31to60, r.overdueOver60])
                Text(m.format(symbol: false), textAlign: TextAlign.right),
            ]),
        ]),
      const Divider(height: 32),
      Text('Invoices', style: Theme.of(context).textTheme.titleMedium),
      if (service.invoices().isEmpty) const EmptyView(title: 'No invoices yet', icon: Icons.receipt_long_outlined),
      for (final i in service.invoices())
        ListTile(
          key: Key('inv-${i.invoiceNo}'),
          title: Text('INV-${i.invoiceNo} · ${service.customer(i.customerId)?.name}'),
          subtitle: Text('${_day.format(i.date)} · due ${_day.format(i.dueDate)} · ${i.total.format()}'
              '${i.tax.isZero ? '' : ' incl. SST ${i.tax.format()}'}'
              '${i.isPaid ? ' · paid' : ' · ${i.outstanding.format()} unpaid'}'),
          trailing: i.isPaid
              ? const Icon(Icons.check_circle_outline)
              : OutlinedButton(onPressed: () => _receive(context, ref, i), child: const Text('Receive payment')),
        ),
      const Divider(height: 32),
      Text('Customers', style: Theme.of(context).textTheme.titleMedium),
      for (final c in service.customers())
        ListTile(
          leading: const Icon(Icons.storefront_outlined),
          title: Text(c.name),
          subtitle: Text([
            if (c.contact.isNotEmpty) c.contact,
            if (c.phone.isNotEmpty) c.phone,
            'pays in ${c.termsDays} days',
            if (!c.isActive) 'inactive',
          ].join(' · ')),
          onTap: () => _editCustomer(context, ref, c),
        ),
    ]);
  }

  void _editCustomer(BuildContext context, WidgetRef ref, Customer? c) {
    final name = TextEditingController(text: c?.name);
    final contact = TextEditingController(text: c?.contact);
    final phone = TextEditingController(text: c?.phone);
    final email = TextEditingController(text: c?.email);
    final terms = TextEditingController(text: '${c?.termsDays ?? 14}');
    var active = c?.isActive ?? true;
    showFormDialog(
      context,
      title: c == null ? 'Add customer' : 'Edit ${c.name}',
      action: 'Save',
      fields: (setState) => [
        _field(name, 'Name', key: const Key('customer-name')),
        _field(contact, 'Contact person'),
        _field(phone, 'Phone', type: TextInputType.phone),
        _field(email, 'Email', type: TextInputType.emailAddress),
        _field(terms, 'Payment terms (days)', type: TextInputType.number),
        SwitchListTile(title: const Text('Active'), value: active, onChanged: (v) => setState(() => active = v)),
      ],
      onSubmit: () async {
        await ref.read(receivablesServiceProvider).saveCustomer(
              actor: ref.read(sessionProvider)!,
              id: c?.id,
              name: name.text,
              contact: contact.text,
              phone: phone.text,
              email: email.text,
              termsDays: int.tryParse(terms.text.trim()) ?? -1,
              isActive: active,
            );
        return 'Customer saved.';
      },
    );
  }

  void _newInvoice(BuildContext context, WidgetRef ref) {
    final service = ref.read(receivablesServiceProvider);
    final customers = service.customers().where((c) => c.isActive).toList();
    String? customerId = customers.firstOrNull?.id;
    final lines = [(text: TextEditingController(), code: ValueNotifier('4000'), amount: TextEditingController())];
    final key = const Uuid().v4();
    showFormDialog(
      context,
      title: 'New invoice',
      action: 'Create invoice',
      width: 560,
      fields: (setState) => [
        DropdownButtonFormField<String>(
          initialValue: customerId,
          decoration: const InputDecoration(labelText: 'Customer'),
          items: [for (final c in customers) DropdownMenuItem(value: c.id, child: Text(c.name))],
          onChanged: (v) => setState(() => customerId = v),
        ),
        for (final (n, l) in lines.indexed)
          Row(children: [
            Expanded(flex: 4, child: _field(l.text, 'Description', key: Key('line-text-$n'))),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                initialValue: l.code.value,
                decoration: const InputDecoration(labelText: 'Kind'),
                items: [
                  for (final e in ReceivablesService.revenueCodes.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => l.code.value = v!),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: _field(l.amount, 'Amount RM', key: Key('line-amount-$n'), type: TextInputType.number)),
          ]),
        TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add line'),
          onPressed: () => setState(() =>
              lines.add((text: TextEditingController(), code: ValueNotifier('4000'), amount: TextEditingController()))),
        ),
      ],
      onSubmit: () async {
        final inv = await service.createInvoice(
          actor: ref.read(sessionProvider)!,
          customerId: customerId ?? '',
          date: ref.read(clockProvider)(),
          lines: [
            for (final l in lines)
              if (l.text.text.trim().isNotEmpty || l.amount.text.trim().isNotEmpty)
                InvoiceLine(
                  description: l.text.text,
                  revenueCode: l.code.value,
                  amount: Money.tryParse(l.amount.text.trim()) ?? Money.zero,
                ),
          ],
          idempotencyKey: key,
        );
        return 'INV-${inv.invoiceNo} created for ${inv.total.format()}.';
      },
    );
  }

  void _receive(BuildContext context, WidgetRef ref, CustomerInvoice i) {
    final amount = TextEditingController(text: i.outstanding.format(symbol: false).replaceAll(',', ''));
    var to = ExpensePaidFrom.bank;
    final key = const Uuid().v4();
    showFormDialog(
      context,
      title: 'Payment for INV-${i.invoiceNo}',
      action: 'Record payment',
      fields: (setState) => [
        _field(amount, 'Amount RM', key: const Key('receipt-amount'), type: TextInputType.number),
        DropdownButtonFormField<ExpensePaidFrom>(
          initialValue: to,
          decoration: const InputDecoration(labelText: 'Received into'),
          items: const [
            DropdownMenuItem(value: ExpensePaidFrom.bank, child: Text('Bank')),
            DropdownMenuItem(value: ExpensePaidFrom.cash, child: Text('Cash')),
          ],
          onChanged: (v) => setState(() => to = v!),
        ),
      ],
      onSubmit: () async {
        await ref.read(receivablesServiceProvider).receive(
              actor: ref.read(sessionProvider)!,
              invoiceId: i.id,
              amount: Money.tryParse(amount.text.trim()) ?? Money.zero,
              paidTo: to,
              date: dateOnly(ref.read(clockProvider)()),
              idempotencyKey: key,
            );
        return 'Payment recorded.';
      },
    );
  }
}
