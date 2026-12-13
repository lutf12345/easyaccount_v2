import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../application/accounting_providers.dart';
import '../domain/account.dart';
import '../domain/journal.dart';
import '../domain/ledger_repository.dart';
import 'accounting_page.dart';

final _day = DateFormat('d MMM yyyy');

/// Runs [action], closes the dialog and shows [done]; shows ledger errors
/// in the dialog.
mixin _Submit<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final key = newKey();
  var busy = false;
  String? error;

  Future<void> submit(Future<void> Function() action, {required String done}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.pop(context);
      messenger?.showSnackBar(SnackBar(content: Text(done)));
    } on LedgerException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget errorText() => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: BBColors.error)),
        );

  Widget dateField(DateTime value, ValueChanged<DateTime> onChanged, {String label = 'Date'}) =>
      OutlinedButton.icon(
        key: const Key('journal-date'),
        icon: const Icon(Icons.event),
        label: Text('$label: ${_day.format(value)}'),
        onPressed: () async {
          final d = await showDatePicker(
              context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: value);
          if (d != null) onChanged(d);
        },
      );
}

Money? _parse(String s) => s.trim().isEmpty ? Money.zero : Money.tryParse(s.replaceAll(',', ''));

class _LineFields {
  String? accountId;
  final debit = TextEditingController();
  final credit = TextEditingController();

  void dispose() {
    debit.dispose();
    credit.dispose();
  }
}

/// A manual journal entry, or (with [opening]) balances brought over from
/// another system, where any difference goes to Opening Balance Equity.
class JournalEntryDialog extends ConsumerStatefulWidget {
  const JournalEntryDialog({super.key, this.opening = false});

  final bool opening;

  @override
  ConsumerState<JournalEntryDialog> createState() => _JournalEntryDialogState();
}

class _JournalEntryDialogState extends ConsumerState<JournalEntryDialog> with _Submit {
  late DateTime _date = dateOnly(ref.read(clockProvider)());
  final _description = TextEditingController();
  final _lines = [_LineFields(), _LineFields()];

  @override
  void dispose() {
    _description.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  (Money, Money)? _totals() {
    var d = Money.zero;
    var c = Money.zero;
    for (final l in _lines) {
      final dv = _parse(l.debit.text);
      final cv = _parse(l.credit.text);
      if (dv == null || cv == null) return null;
      d += dv;
      c += cv;
    }
    return (d, c);
  }

  Future<void> _post() async {
    final session = ref.read(sessionProvider)!;
    final service = ref.read(accountingServiceProvider);
    final filled = _lines.where((l) => l.debit.text.trim().isNotEmpty || l.credit.text.trim().isNotEmpty);
    for (final l in filled) {
      if (l.accountId == null) {
        setState(() => error = 'Choose an account on every line with an amount.');
        return;
      }
      if (_parse(l.debit.text) == null || _parse(l.credit.text) == null) {
        setState(() => error = 'Amounts must be numbers, like 120.50.');
        return;
      }
    }
    if (widget.opening) {
      await submit(
        () => service.postOpeningBalances(
          actor: session,
          date: _date,
          balances: {
            for (final l in filled) l.accountId!: _parse(l.debit.text)! - _parse(l.credit.text)!,
          },
          idempotencyKey: key,
        ),
        done: 'Opening balances posted.',
      );
    } else {
      await submit(
        () => service.postManual(
          actor: session,
          date: _date,
          description: _description.text,
          lines: [
            for (final l in filled)
              JournalLineInput(
                  accountId: l.accountId!, debit: _parse(l.debit.text), credit: _parse(l.credit.text)),
          ],
          idempotencyKey: key,
        ),
        done: 'Journal entry posted.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts =
        (ref.watch(booksProvider).value?.accounts ?? const <Account>[]).where((a) => a.isActive).toList();
    final totals = _totals();
    final locked = ref.watch(lockedThroughProvider).value;
    return AlertDialog(
      title: Text(widget.opening ? 'Opening balances' : 'New journal entry'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (widget.opening)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Enter each balance from your old books on the day before you start. '
                    'Any difference goes to Opening Balance Equity (3900).'),
              ),
            dateField(_date, (d) => setState(() => _date = d),
                label: widget.opening ? 'Balances as at' : 'Date'),
            if (locked != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text(lockNote(locked))),
            if (!widget.opening)
              TextField(
                key: const Key('journal-description'),
                controller: _description,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
            const SizedBox(height: 8),
            for (var i = 0; i < _lines.length; i++)
              Row(children: [
                Expanded(
                  flex: 5,
                  child: DropdownButtonFormField<String>(
                    key: Key('journal-account-$i'),
                    initialValue: _lines[i].accountId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Account'),
                    items: [for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.label))],
                    onChanged: (v) => setState(() => _lines[i].accountId = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    key: Key('journal-debit-$i'),
                    controller: _lines[i].debit,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Debit'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    key: Key('journal-credit-$i'),
                    controller: _lines[i].credit,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Credit'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ]),
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add line'),
              onPressed: () => setState(() => _lines.add(_LineFields())),
            ),
            if (totals != null)
              Text(
                widget.opening
                    ? 'Debits ${totals.$1.format()} · credits ${totals.$2.format()} · '
                        'to Opening Balance Equity ${amountText(totals.$1 - totals.$2)}'
                    : 'Debits ${totals.$1.format()} · credits ${totals.$2.format()}'
                        '${totals.$1 == totals.$2 ? ' · balanced' : ' · difference ${amountText(totals.$1 - totals.$2)}'}',
              ),
            errorText(),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: busy ? null : _post,
          child: Text(widget.opening ? 'Post opening balances' : 'Post entry'),
        ),
      ],
    );
  }
}

class ReverseEntryDialog extends ConsumerStatefulWidget {
  const ReverseEntryDialog({super.key, required this.entry});

  final JournalEntry entry;

  @override
  ConsumerState<ReverseEntryDialog> createState() => _ReverseEntryDialogState();
}

class _ReverseEntryDialogState extends ConsumerState<ReverseEntryDialog> with _Submit {
  late DateTime _date = dateOnly(ref.read(clockProvider)());
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Reverse entry #${widget.entry.entryNo}'),
        content: SizedBox(
          width: 420,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Posts the opposite entry, so "${widget.entry.description}" no longer counts. '
                'The original stays in the journal.'),
            const SizedBox(height: 12),
            dateField(_date, (d) => setState(() => _date = d)),
            TextField(
              key: const Key('reverse-reason'),
              controller: _reason,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
            errorText(),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: busy
                ? null
                : () => submit(
                      () => ref.read(accountingServiceProvider).reverse(
                            actor: ref.read(sessionProvider)!,
                            entryId: widget.entry.id,
                            date: _date,
                            reason: _reason.text,
                            idempotencyKey: key,
                          ),
                      done: 'Entry #${widget.entry.entryNo} reversed.',
                    ),
            child: const Text('Reverse entry'),
          ),
        ],
      );
}

/// Locks a period, or closes the year (closing entry, then lock).
class PeriodCloseDialog extends ConsumerStatefulWidget {
  const PeriodCloseDialog({super.key, required this.yearEnd});

  final bool yearEnd;

  @override
  ConsumerState<PeriodCloseDialog> createState() => _PeriodCloseDialogState();
}

class _PeriodCloseDialogState extends ConsumerState<PeriodCloseDialog> with _Submit {
  late DateTime _date = () {
    final today = ref.read(clockProvider)();
    return widget.yearEnd ? DateTime(today.year - 1, 12, 31) : DateTime(today.year, today.month, 0);
  }();

  @override
  Widget build(BuildContext context) {
    final service = ref.read(accountingServiceProvider);
    final session = ref.read(sessionProvider)!;
    return AlertDialog(
      title: Text(widget.yearEnd ? 'Close the year' : 'Lock period'),
      content: SizedBox(
        width: 440,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.yearEnd
              ? 'Moves the year\'s profit or loss into Retained Earnings (3200) with a closing entry, '
                  'then locks every date up to the year end. This cannot be undone here.'
              : 'Nothing can be posted on or before this date afterwards. This cannot be undone here.'),
          const SizedBox(height: 12),
          dateField(_date, (d) => setState(() => _date = d), label: widget.yearEnd ? 'Year end' : 'Lock through'),
          errorText(),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: busy
              ? null
              : () => submit(
                    () => widget.yearEnd
                        ? service.closeYear(actor: session, yearEnd: _date)
                        : service.lockThrough(actor: session, date: _date),
                    done: widget.yearEnd
                        ? 'Year closed to ${_day.format(_date)}.'
                        : 'Books locked through ${_day.format(_date)}.',
                  ),
          child: Text(widget.yearEnd ? 'Close the year' : 'Lock'),
        ),
      ],
    );
  }
}

/// Adds an account, or renames [account].
class AccountDialog extends ConsumerStatefulWidget {
  const AccountDialog({super.key, this.account});

  final Account? account;

  @override
  ConsumerState<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends ConsumerState<AccountDialog> with _Submit {
  final _code = TextEditingController();
  late final _name = TextEditingController(text: widget.account?.name ?? '');
  var _subtype = AccountSubtype.operatingExpense;
  var _cashFlow = CashFlowCategory.operating;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.account;
    final service = ref.read(accountingServiceProvider);
    final session = ref.read(sessionProvider)!;
    return AlertDialog(
      title: Text(editing == null ? 'Add account' : 'Rename ${editing.code}'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (editing == null)
            TextField(
              key: const Key('account-code'),
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Code (4 digits)'),
            ),
          TextField(
            key: const Key('account-name'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          if (editing == null) ...[
            DropdownButtonFormField<AccountSubtype>(
              key: const Key('account-subtype'),
              initialValue: _subtype,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kind'),
              items: [
                for (final s in AccountSubtype.values) DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => _subtype = v!),
            ),
            DropdownButtonFormField<CashFlowCategory>(
              key: const Key('account-cash-flow'),
              initialValue: _cashFlow,
              decoration: const InputDecoration(labelText: 'Cash flow section'),
              items: const [
                DropdownMenuItem(value: CashFlowCategory.cash, child: Text('Is cash or bank')),
                DropdownMenuItem(value: CashFlowCategory.operating, child: Text('Operating')),
                DropdownMenuItem(value: CashFlowCategory.investing, child: Text('Investing')),
                DropdownMenuItem(value: CashFlowCategory.financing, child: Text('Financing')),
              ],
              onChanged: (v) => setState(() => _cashFlow = v!),
            ),
          ],
          errorText(),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: busy
              ? null
              : () => submit(
                    () => editing == null
                        ? service.addAccount(
                            actor: session,
                            code: _code.text,
                            name: _name.text,
                            subtype: _subtype,
                            cashFlowCategory: _cashFlow)
                        : service.renameAccount(actor: session, accountId: editing.id, name: _name.text),
                    done: editing == null ? 'Account added.' : 'Account renamed.',
                  ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
