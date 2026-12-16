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
import '../domain/expense.dart';

typedef _ExpenseQuery = ({ExpenseStatus? status, String query});

final _expensesProvider =
    FutureProvider.autoDispose.family<List<Expense>, _ExpenseQuery>((ref, q) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  return ref.watch(expenseServiceProvider).list(status: q.status, query: q.query);
});

final _dateFormat = DateFormat('d MMM yyyy');

/// Expenses list with approval (PRD 4.5).
class ExpensesPage extends ConsumerStatefulWidget {
  const ExpensesPage({super.key});

  @override
  ConsumerState<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends ConsumerState<ExpensesPage> {
  ExpenseStatus? _status;
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final granted = ref.watch(currentPermissionsProvider);
    final expenses = ref.watch(_expensesProvider((status: _status, query: _query)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (granted.contains(Permission.expensesCreate))
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Record expense'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const ExpenseFormDialog(),
                ),
              ),
            SizedBox(
              width: 280,
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Name, number, supplier, category',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          ]),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _status == null,
                onSelected: (_) => setState(() => _status = null),
              ),
              for (final s in ExpenseStatus.values) ...[
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(s.label),
                  selected: _status == s,
                  onSelected: (_) => setState(() => _status = s),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: expenses.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(message: '$e'),
            data: (list) => list.isEmpty
                ? const EmptyView(
                    icon: Icons.receipt_long_outlined,
                    title: 'No expenses found',
                    message: 'Recorded expenses appear here.',
                  )
                : ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final e = list[i];
                      return ListTile(
                        title: Text(e.name),
                        subtitle: Text('${e.expenseNo} · ${_dateFormat.format(e.date)}'
                            ' · ${e.category.name}'
                            '${e.supplierName.isEmpty ? '' : ' · ${e.supplierName}'}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          ExpenseStatusChip(status: e.status),
                          const SizedBox(width: 12),
                          Text(e.amount.format(),
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ]),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => _ExpenseDetailDialog(expense: e),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class ExpenseStatusChip extends StatelessWidget {
  const ExpenseStatusChip({super.key, required this.status});

  final ExpenseStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ExpenseStatus.pendingApproval => BBColors.warning,
      ExpenseStatus.approved => BBColors.success,
      ExpenseStatus.rejected || ExpenseStatus.reversed => BBColors.muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status.label,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class ExpenseFormDialog extends ConsumerStatefulWidget {
  const ExpenseFormDialog({super.key});

  @override
  ConsumerState<ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends ConsumerState<ExpenseFormDialog> {
  final _key = const Uuid().v4();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _supplier = TextEditingController();
  final _description = TextEditingController();
  String? _categoryId;
  var _paidFrom = ExpensePaidFrom.cash;
  late DateTime _date = dateOnly(ref.read(clockProvider)());
  List<ExpenseCategory> _categories = const [];
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(expenseServiceProvider).categories().then((c) {
      if (mounted) setState(() => _categories = c);
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _supplier, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save({required bool approve}) async {
    final amount = Money.tryParse(_amount.text);
    if (amount == null || _categoryId == null) {
      setState(() => _error = amount == null
          ? 'Enter the amount in RM, e.g. 95.00.'
          : 'Choose a category.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(expenseServiceProvider).submit(
            actor: ref.read(sessionProvider)!,
            approveNow: approve,
            idempotencyKey: _key,
            input: ExpenseInput(
              name: _name.text,
              categoryId: _categoryId!,
              amount: amount,
              date: _date,
              paidFrom: _paidFrom,
              supplierName: _supplier.text.trim(),
              description: _description.text.trim(),
            ),
          );
      if (mounted) Navigator.pop(context);
    } on ExpenseException catch (e) {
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
    final canApprove =
        ref.watch(currentPermissionsProvider).contains(Permission.expensesApprove);
    final today = dateOnly(ref.watch(clockProvider)());
    return AlertDialog(
      title: const Text('Record expense'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('expense-name'),
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'What was it for?'),
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const ValueKey('expense-category'),
              initialValue: _categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in _categories) DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            TextField(
              key: const ValueKey('expense-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (RM)'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Date'),
              subtitle: Text(_dateFormat.format(_date)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: today.subtract(const Duration(days: 366)),
                  lastDate: today,
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            DropdownButtonFormField<ExpensePaidFrom>(
              isExpanded: true,
              initialValue: _paidFrom,
              decoration: const InputDecoration(labelText: 'Paid from'),
              items: [
                for (final p in ExpensePaidFrom.values)
                  DropdownMenuItem(value: p, child: Text(p.label)),
              ],
              onChanged: (v) => setState(() => _paidFrom = v ?? _paidFrom),
            ),
            TextField(
              controller: _supplier,
              decoration: const InputDecoration(labelText: 'Supplier (optional)'),
            ),
            TextField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: BBColors.error)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        if (canApprove)
          OutlinedButton(
            onPressed: _busy ? null : () => _save(approve: true),
            child: const Text('Save and approve'),
          ),
        FilledButton(
          onPressed: _busy ? null : () => _save(approve: false),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ExpenseDetailDialog extends ConsumerStatefulWidget {
  const _ExpenseDetailDialog({required this.expense});

  final Expense expense;

  @override
  ConsumerState<_ExpenseDetailDialog> createState() => _ExpenseDetailDialogState();
}

class _ExpenseDetailDialogState extends ConsumerState<_ExpenseDetailDialog> {
  final _key = const Uuid().v4();
  var _busy = false;
  String? _error;

  Future<void> _run(Future<Expense> Function() action, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      Navigator.pop(context);
      showResultSnackBar(context, done);
    } on ExpenseException catch (e) {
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

  Future<String?> _askReason(String title) => showDialog<String>(
        context: context,
        builder: (context) {
          final reason = TextEditingController();
          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: reason,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Navigator.pop(context, reason.text),
                child: const Text('Confirm'),
              ),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    final session = ref.watch(sessionProvider)!;
    final canApprove =
        ref.watch(currentPermissionsProvider).contains(Permission.expensesApprove);
    final service = ref.read(expenseServiceProvider);

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 120,
                child: Text(label, style: const TextStyle(color: BBColors.muted))),
            Expanded(child: Text(value)),
          ]),
        );

    return AlertDialog(
      title: Text(e.name),
      content: SizedBox(
        width: 440,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExpenseStatusChip(status: e.status),
          const SizedBox(height: 12),
          row('Number', e.expenseNo),
          row('Amount', e.amount.format()),
          row('Date', _dateFormat.format(e.date)),
          row('Category', e.category.name),
          row('Paid from', e.paidFrom.label),
          if (e.supplierName.isNotEmpty) row('Supplier', e.supplierName),
          if (e.description.isNotEmpty) row('Notes', e.description),
          row('Recorded by', e.createdByName),
          if (e.rejectionReason != null) row('Rejected because', e.rejectionReason!),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: BBColors.error)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        if (canApprove && e.status == ExpenseStatus.pendingApproval) ...[
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    final reason = await _askReason('Reject ${e.expenseNo}?');
                    if (reason == null) return;
                    await _run(
                        () => service.reject(actor: session, expenseId: e.id, reason: reason),
                        '${e.expenseNo} rejected.');
                  },
            child: const Text('Reject'),
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(
                    () => service.approve(actor: session, expenseId: e.id, idempotencyKey: _key),
                    '${e.expenseNo} approved and posted.'),
            child: const Text('Approve'),
          ),
        ],
        if (canApprove && e.status == ExpenseStatus.approved)
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    final reason = await _askReason('Reverse ${e.expenseNo}?');
                    if (reason == null) return;
                    await _run(
                        () => service.reverse(
                            actor: session, expenseId: e.id, reason: reason, idempotencyKey: _key),
                        '${e.expenseNo} reversed.');
                  },
            child: const Text('Reverse'),
          ),
      ],
    );
  }
}
