import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/state_views.dart';
import '../application/accounting_providers.dart';
import '../domain/account.dart';
import '../domain/journal.dart';
import '../domain/ledger_repository.dart';
import '../domain/statements.dart';
import 'journal_dialogs.dart';

final _day = DateFormat('d MMM yyyy');

/// Amount as the statements show it: negatives in brackets.
String amountText(Money m) => m.isNegative ? '(${(-m).format()})' : m.format();

/// The books: statements, journal, ledgers and the chart of accounts
/// (PRD 4.6, plan section 8).
class AccountingPage extends ConsumerWidget {
  const AccountingPage({super.key});

  static const tabs = [
    'Profit or loss',
    'Balance sheet',
    'Changes in equity',
    'Cash flow',
    'Trial balance',
    'Journal',
    'Ledger',
    'Accounts',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(accountingPeriodProvider);
    final locked = ref.watch(lockedThroughProvider).value;
    final canPost = ref.watch(currentPermissionsProvider).contains(Permission.accountingPostManual);
    final books = ref.watch(booksProvider);

    return DefaultTabController(
      length: tabs.length,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('accounting-period'),
                icon: const Icon(Icons.date_range),
                label: Text('${_day.format(period.start)} – ${_day.format(period.end)}'),
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDateRange: period,
                  );
                  if (picked != null) ref.read(accountingPeriodProvider.notifier).set(picked);
                },
              ),
              if (locked != null)
                Chip(
                  avatar: const Icon(Icons.lock_outline, size: 18),
                  label: Text('Closed through ${_day.format(locked)}'),
                ),
              if (canPost) ...[
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New journal entry'),
                  onPressed: () => showDialog<void>(
                      context: context, builder: (_) => const JournalEntryDialog()),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (v) => switch (v) {
                    'opening' => showDialog<void>(
                        context: context,
                        builder: (_) => const JournalEntryDialog(opening: true)),
                    'lock' => showDialog<void>(
                        context: context, builder: (_) => const PeriodCloseDialog(yearEnd: false)),
                    _ => showDialog<void>(
                        context: context, builder: (_) => const PeriodCloseDialog(yearEnd: true)),
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'opening', child: Text('Opening balances')),
                    PopupMenuItem(value: 'lock', child: Text('Lock period')),
                    PopupMenuItem(value: 'close', child: Text('Close the year')),
                  ],
                ),
              ],
            ],
          ),
        ),
        TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
          for (final t in tabs) Tab(text: t),
        ]),
        Expanded(
          child: books.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(message: '$e'),
            data: (b) => TabBarView(children: [
              _ProfitAndLossView(b.profitAndLoss(from: period.start, to: period.end)),
              _BalanceSheetView(b.balanceSheet(asOf: period.end)),
              _EquityView(b.equityChanges(from: period.start, to: period.end), period),
              _CashFlowView(b.cashFlow(from: period.start, to: period.end), period),
              _TrialBalanceView(b, period.end),
              _JournalView(b, period, canPost: canPost),
              _LedgerView(b, period),
              _AccountsView(b, canPost: canPost),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Statement layout
// ---------------------------------------------------------------------------

sealed class _Row {
  const _Row();
}

class _Heading extends _Row {
  const _Heading(this.text);
  final String text;
}

class _Line extends _Row {
  const _Line(this.label, this.amount, {this.indent = 1, this.total = false, this.double = false});
  final String label;
  final Money amount;
  final int indent;
  final bool total;
  final bool double;
}

List<_Row> _lines(StatementSection s, {bool negate = false}) => [
      for (final l in s.lines) _Line(l.label, negate ? -l.amount : l.amount, indent: 2),
    ];

class _Statement extends StatelessWidget {
  const _Statement({required this.title, required this.subtitle, required this.rows, this.footer});

  final String title;
  final String subtitle;
  final List<_Row> rows;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(title, style: theme.textTheme.titleLarge),
          Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: BBColors.muted)),
          const SizedBox(height: 12),
          for (final r in rows)
            switch (r) {
              _Heading(:final text) => Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 4),
                  child: Text(text, style: theme.textTheme.titleSmall),
                ),
              _Line() => Container(
                  padding: EdgeInsets.only(left: 16.0 * r.indent, top: 3, bottom: 3),
                  decoration: r.total
                      ? BoxDecoration(
                          border: Border(
                          top: const BorderSide(color: BBColors.border),
                          bottom: r.double
                              ? const BorderSide(color: BBColors.charcoal, width: 3)
                              : BorderSide.none,
                        ))
                      : null,
                  child: Row(children: [
                    Expanded(
                      child: Text(r.label,
                          style: r.total ? const TextStyle(fontWeight: FontWeight.w600) : null),
                    ),
                    Text(amountText(r.amount),
                        style: TextStyle(
                            fontFeatures: const [FontFeature.tabularFigures()],
                            fontWeight: r.total ? FontWeight.w600 : null)),
                  ]),
                ),
            },
          if (footer != null) ...[const SizedBox(height: 16), footer!],
        ]),
      ),
    );
  }
}

Widget _check(bool ok, String good, String bad) => Row(children: [
      Icon(ok ? Icons.check_circle : Icons.error, color: ok ? BBColors.success : BBColors.error, size: 20),
      const SizedBox(width: 8),
      Expanded(child: Text(ok ? good : bad)),
    ]);

String _range(DateTimeRange r) => '${_day.format(r.start)} to ${_day.format(r.end)}';

class _ProfitAndLossView extends StatelessWidget {
  const _ProfitAndLossView(this.pl);
  final ProfitAndLoss pl;

  @override
  Widget build(BuildContext context) => _Statement(
        title: 'Statement of profit or loss',
        subtitle: 'For ${_day.format(pl.from)} to ${_day.format(pl.to)}',
        rows: [
          const _Heading('Revenue'),
          ..._lines(pl.revenue),
          if (!pl.returns.isEmpty) ...[
            const _Heading('Less: returns and discounts'),
            ..._lines(pl.returns),
          ],
          _Line('Net revenue', pl.netRevenue, total: true),
          const _Heading('Less: cost of sales'),
          ..._lines(pl.costOfSales),
          _Line('Gross profit', pl.grossProfit, total: true),
          if (!pl.otherIncome.isEmpty) ...[
            const _Heading('Add: other income'),
            ..._lines(pl.otherIncome),
          ],
          const _Heading('Less: expenses'),
          ..._lines(pl.expenses),
          _Line('Total expenses', pl.expenses.total, total: true),
          _Line(pl.profit.isNegative ? 'Loss for the period' : 'Profit for the period', pl.profit,
              total: true, double: true, indent: 0),
        ],
      );
}

class _BalanceSheetView extends StatelessWidget {
  const _BalanceSheetView(this.bs);
  final BalanceSheet bs;

  @override
  Widget build(BuildContext context) => _Statement(
        title: 'Statement of financial position',
        subtitle: 'As at ${_day.format(bs.asOf)}',
        rows: [
          const _Heading('Non-current assets'),
          ..._lines(bs.nonCurrentAssets),
          if (!bs.accumulatedDepreciation.isZero)
            _Line('Less: accumulated depreciation', -bs.accumulatedDepreciation, indent: 2),
          _Line('Total non-current assets', bs.netNonCurrentAssets, total: true),
          const _Heading('Current assets'),
          ..._lines(bs.currentAssets),
          _Line('Total current assets', bs.currentAssets.total, total: true),
          _Line('Total assets', bs.totalAssets, total: true, double: true, indent: 0),
          const _Heading('Equity'),
          ..._lines(bs.equity),
          _Line(bs.profit.isNegative ? 'Add: loss for the period' : 'Add: profit for the period', bs.profit,
              indent: 2),
          if (!bs.drawings.isZero) _Line('Less: drawings', -bs.drawings, indent: 2),
          _Line('Total equity', bs.totalEquity, total: true),
          const _Heading('Non-current liabilities'),
          ..._lines(bs.nonCurrentLiabilities),
          const _Heading('Current liabilities'),
          ..._lines(bs.currentLiabilities),
          _Line('Total liabilities', bs.totalLiabilities, total: true),
          _Line('Total equity and liabilities', bs.totalEquity + bs.totalLiabilities,
              total: true, double: true, indent: 0),
        ],
        footer: _check(bs.isBalanced, 'Assets equal equity plus liabilities.',
            'Out of balance by ${amountText(bs.totalAssets - bs.totalEquity - bs.totalLiabilities)}.'),
      );
}

class _EquityView extends StatelessWidget {
  const _EquityView(this.ce, this.period);
  final EquityChanges ce;
  final DateTimeRange period;

  @override
  Widget build(BuildContext context) => _Statement(
        title: 'Statement of changes in equity',
        subtitle: 'For ${_range(period)}',
        rows: [
          _Line('Opening equity', ce.opening, indent: 0),
          _Line('Add: capital introduced', ce.capitalIntroduced),
          _Line(ce.profit.isNegative ? 'Less: loss for the period' : 'Add: profit for the period', ce.profit),
          _Line('Less: drawings', -ce.drawings),
          if (!ce.otherMovements.isZero) _Line('Other movements', ce.otherMovements),
          _Line('Closing equity', ce.closing, total: true, double: true, indent: 0),
        ],
      );
}

class _CashFlowView extends StatelessWidget {
  const _CashFlowView(this.cf, this.period);
  final CashFlowStatement cf;
  final DateTimeRange period;

  @override
  Widget build(BuildContext context) => _Statement(
        title: 'Statement of cash flows (direct method)',
        subtitle: 'For ${_range(period)}',
        rows: [
          const _Heading('Operating activities'),
          _Line('Received from customers', cf.receivedFromCustomers, indent: 2),
          _Line('Paid to suppliers and for expenses', cf.paidToSuppliers, indent: 2),
          _Line('Paid to employees', cf.paidToEmployees, indent: 2),
          _Line('Net cash from operating activities', cf.operating, total: true),
          const _Heading('Investing activities'),
          ..._lines(cf.investing),
          _Line('Net cash from investing activities', cf.investing.total, total: true),
          const _Heading('Financing activities'),
          ..._lines(cf.financing),
          _Line('Net cash from financing activities', cf.financing.total, total: true),
          _Line('Net change in cash', cf.netChange, total: true, indent: 0),
          _Line('Cash and bank at the start', cf.opening, indent: 0),
          _Line('Cash and bank at the end', cf.closing, total: true, double: true, indent: 0),
        ],
      );
}

// ---------------------------------------------------------------------------
// Tables
// ---------------------------------------------------------------------------

class _Cells extends StatelessWidget {
  const _Cells(this.cells, {this.header = false, this.flex = const [2, 5, 2, 2, 2]});

  final List<String> cells;
  final bool header;
  final List<int> flex;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: header ? FontWeight.w600 : null,
      color: header ? BBColors.muted : null,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        for (var i = 0; i < cells.length; i++)
          Expanded(
            flex: flex[i],
            child: Text(cells[i],
                style: style, textAlign: i >= 2 ? TextAlign.right : TextAlign.left),
          ),
      ]),
    );
  }
}

String _money(Money m) => m.isZero ? '' : m.format(symbol: false);

class _TrialBalanceView extends StatelessWidget {
  const _TrialBalanceView(this.books, this.asOf);
  final Books books;
  final DateTime asOf;

  @override
  Widget build(BuildContext context) {
    final bs = books.balanceSheet(asOf: asOf);
    final rows = <(Account, Money)>[];
    final ledgers = [for (final a in books.accounts) books.generalLedger(a, to: asOf)];
    for (final l in ledgers) {
      if (l.closing.isZero) continue;
      final net = l.account.normalBalance == NormalBalance.debit ? l.closing : -l.closing;
      rows.add((l.account, net));
    }
    final debit = rows.fold(Money.zero, (s, r) => r.$2.isNegative ? s : s + r.$2);
    final credit = rows.fold(Money.zero, (s, r) => r.$2.isNegative ? s - r.$2 : s);
    const flex = [1, 5, 2, 2];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Trial balance as at ${_day.format(asOf)}', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const _Cells(['Folio', 'Account', 'Debit (RM)', 'Credit (RM)'], header: true, flex: flex),
      for (final (a, net) in rows)
        _Cells([a.code, a.name, net.isNegative ? '' : _money(net), net.isNegative ? _money(-net) : ''],
            flex: flex),
      const Divider(),
      _Cells(['', 'Total', debit.format(symbol: false), credit.format(symbol: false)], header: true, flex: flex),
      const SizedBox(height: 12),
      _check(debit == credit && bs.isBalanced, 'Debits equal credits.', 'Debits and credits differ.'),
    ]);
  }
}

class _JournalView extends ConsumerWidget {
  const _JournalView(this.books, this.period, {required this.canPost});
  final Books books;
  final DateTimeRange period;
  final bool canPost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = {for (final a in books.accounts) a.id: a};
    final entries = books.entries(from: period.start, to: period.end).reversed.toList();
    if (entries.isEmpty) {
      return const EmptyView(title: 'No entries in this period', icon: Icons.receipt_long_outlined);
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final reversible = canPost &&
            !e.isReversed &&
            (e.source == JournalSource.manual || e.source == JournalSource.opening);
        return Card(
          child: ExpansionTile(
            key: Key('entry-${e.entryNo}'),
            title: Text('#${e.entryNo} · ${e.description}'),
            subtitle: Text([
              _day.format(e.date),
              e.source.name,
              e.totalDebit.format(),
              if (e.isReversed) 'reversed',
              if (e.reversesEntryId != null) 'reversal',
            ].join(' · ')),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              const _Cells(['Folio', 'Particulars', 'Debit (RM)', 'Credit (RM)'],
                  header: true, flex: [1, 5, 2, 2]),
              for (final l in e.lines)
                _Cells([
                  accounts[l.accountId]?.code ?? '',
                  (l.credit.isZero ? '' : '    ') + (accounts[l.accountId]?.name ?? ''),
                  _money(l.debit),
                  _money(l.credit),
                ], flex: const [1, 5, 2, 2]),
              if (reversible)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.undo),
                    label: const Text('Reverse'),
                    onPressed: () => showDialog<void>(
                        context: context, builder: (_) => ReverseEntryDialog(entry: e)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LedgerView extends StatefulWidget {
  const _LedgerView(this.books, this.period);
  final Books books;
  final DateTimeRange period;

  @override
  State<_LedgerView> createState() => _LedgerViewState();
}

class _LedgerViewState extends State<_LedgerView> {
  String? _accountId;

  @override
  Widget build(BuildContext context) {
    final b = widget.books;
    final accounts = b.accounts;
    Account byCode(String c) => accounts.firstWhere((a) => a.code == c);
    final account =
        accounts.where((a) => a.id == _accountId).firstOrNull ?? byCode('1100');
    final gl = b.generalLedger(account, from: widget.period.start, to: widget.period.end);
    final receivable = b.generalLedger(byCode('1200'), to: widget.period.end).closing;
    final payable = b.generalLedger(byCode('2000'), to: widget.period.end).closing;
    const flex = [2, 5, 2, 2, 2];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 360,
          child: DropdownButtonFormField<String>(
            key: const Key('ledger-account'),
            initialValue: account.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Account'),
            items: [
              for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.label)),
            ],
            onChanged: (v) => setState(() => _accountId = v),
          ),
        ),
        ActionChip(
          avatar: const Icon(Icons.call_received, size: 18),
          label: Text('Receivables ${receivable.format()}'),
          onPressed: () => setState(() => _accountId = byCode('1200').id),
        ),
        ActionChip(
          avatar: const Icon(Icons.call_made, size: 18),
          label: Text('Payables ${payable.format()}'),
          onPressed: () => setState(() => _accountId = byCode('2000').id),
        ),
      ]),
      const SizedBox(height: 16),
      Text('${account.label} · normal balance ${account.normalBalance.name}',
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      const _Cells(['Date', 'Particulars', 'Debit (RM)', 'Credit (RM)', 'Balance (RM)'],
          header: true, flex: flex),
      _Cells([_day.format(widget.period.start), 'Balance brought forward', '', '', amountText(gl.opening)],
          flex: flex),
      for (final r in gl.rows)
        _Cells([_day.format(r.date), r.particulars, _money(r.debit), _money(r.credit), amountText(r.balance)],
            flex: flex),
      const Divider(),
      _Cells(['', 'Balance carried forward', '', '', amountText(gl.closing)], header: true, flex: flex),
    ]);
  }
}

class _AccountsView extends ConsumerWidget {
  const _AccountsView(this.books, {required this.canPost});
  final Books books;
  final bool canPost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = books.accounts;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (canPost)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add account'),
            onPressed: () => showDialog<void>(context: context, builder: (_) => const AccountDialog()),
          ),
        ),
      for (final type in AccountType.values) ...[
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Text('${type.name[0].toUpperCase()}${type.name.substring(1)}',
              style: Theme.of(context).textTheme.titleSmall),
        ),
        for (final a in accounts.where((a) => a.type == type))
          ListTile(
            key: Key('account-${a.code}'),
            dense: true,
            enabled: a.isActive,
            leading: Text(a.code, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            title: Text(a.name),
            subtitle: Text([
              a.subtype.label,
              if (a.isSystem) 'used by the app',
              if (!a.isActive) 'inactive',
            ].join(' · ')),
            trailing: canPost
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Rename ${a.name}',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () =>
                          showDialog<void>(context: context, builder: (_) => AccountDialog(account: a)),
                    ),
                    if (!a.isSystem)
                      Switch(
                        value: a.isActive,
                        onChanged: (v) async {
                          final session = ref.read(sessionProvider)!;
                          try {
                            await ref
                                .read(accountingServiceProvider)
                                .setAccountActive(actor: session, accountId: a.id, active: v);
                          } on LedgerException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(e.message)));
                            }
                          }
                        },
                      ),
                  ])
                : null,
          ),
      ],
    ]);
  }
}

/// A new idempotency key per dialog.
String newKey() => const Uuid().v4();

/// Shown in dialogs: the earliest date that can still be posted.
String lockNote(DateTime? locked) =>
    locked == null ? '' : 'Books are closed through ${_day.format(dateOnly(locked))}.';
