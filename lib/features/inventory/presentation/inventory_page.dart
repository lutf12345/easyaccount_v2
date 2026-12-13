import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/state_views.dart';
import '../../expenses/domain/expense.dart';
import '../application/inventory_providers.dart';
import '../application/inventory_service.dart';
import '../domain/inventory.dart';

final _dateFormat = DateFormat('d MMM yyyy');
final _timeFormat = DateFormat('d MMM, h:mm a');

String qtyWithUnit(Decimal q, BaseUnit unit) => '${formatQuantity(q)} ${unit.symbol}';

/// Average cost per base unit: RM 2.20 for pieces, RM 0.0070 for g and ml.
String unitCostText(Ingredient i) {
  final avg = i.stock.averageCost;
  return i.baseUnit == BaseUnit.pcs
      ? 'RM ${avg.toStringAsFixed(2)} / pc'
      : 'RM ${avg.toStringAsFixed(4)} / ${i.baseUnit.symbol}';
}

Decimal? _parseQty(String text) {
  final v = Decimal.tryParse(text.trim().replaceAll(',', ''));
  return v;
}

/// Stock on hand, alerts and movements (PRD 4.4).
class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

enum _Filter { all, low, out }

class _InventoryPageState extends ConsumerState<InventoryPage> {
  var _query = '';
  var _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final ingredients = ref.watch(ingredientsProvider);
    final valuation = ref.watch(stockValuationProvider).value;
    final alerts = ref.watch(stockAlertsProvider).value ?? const [];
    final total = valuation?.values.fold(Money.zero, (s, v) => s + v);

    return DefaultTabController(
      length: 2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add ingredient'),
                onPressed: () => showDialog<void>(
                    context: context, builder: (_) => const IngredientDialog()),
              ),
              SizedBox(
                width: 260,
                child: TextField(
                  key: const ValueKey('ingredient-search'),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search ingredients',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                ),
              ),
              if (total != null)
                Text('Stock value ${total.format()}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              if (valuation != null)
                Text(
                  [
                    for (final a in InventoryAccount.values)
                      '${a.label} ${(valuation[a] ?? Money.zero).format()}',
                  ].join(' · '),
                  style: const TextStyle(color: BBColors.muted),
                ),
            ],
          ),
        ),
        if (alerts.isNotEmpty) _AlertsStrip(alerts: alerts),
        const TabBar(tabs: [Tab(text: 'Stock'), Tab(text: 'Movements')]),
        Expanded(
          child: TabBarView(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    for (final (f, label) in [
                      (_Filter.all, 'All'),
                      (_Filter.low, 'Low stock'),
                      (_Filter.out, 'Out of stock'),
                    ]) ...[
                      ChoiceChip(
                        label: Text(label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: ingredients.when(
                  loading: () => const LoadingView(),
                  error: (e, _) => ErrorView(message: '$e'),
                  data: (all) {
                    final list = [
                      for (final i in all)
                        if ((_query.isEmpty || i.name.toLowerCase().contains(_query)) &&
                            switch (_filter) {
                              _Filter.all => true,
                              _Filter.low => i.status == StockStatus.low,
                              _Filter.out => i.status == StockStatus.out,
                            })
                          i,
                    ];
                    if (list.isEmpty) {
                      return const EmptyView(
                        icon: Icons.inventory_2_outlined,
                        title: 'No ingredients found',
                        message: 'Add the ingredients your recipes use, then record their stock.',
                      );
                    }
                    return ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, n) {
                        final i = list[n];
                        return ListTile(
                          key: ValueKey('ingredient-${i.name}'),
                          title: Text(i.name),
                          subtitle: Text('${unitCostText(i)} · ${i.account.label}'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            StockStatusChip(status: i.status),
                            const SizedBox(width: 12),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(qtyWithUnit(i.stock.quantity, i.baseUnit),
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(i.stock.value.format(),
                                    style: const TextStyle(color: BBColors.muted, fontSize: 12)),
                              ],
                            ),
                          ]),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => IngredientDetailPage(ingredientId: i.id))),
                        );
                      },
                    );
                  },
                ),
              ),
            ]),
            const _MovementList(ingredientId: null),
          ]),
        ),
      ]),
    );
  }
}

class _AlertsStrip extends StatelessWidget {
  const _AlertsStrip({required this.alerts});

  final List<StockAlert> alerts;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in alerts.take(6))
            ActionChip(
              avatar: Icon(alertIcon(a.type), size: 18, color: alertColor(a.type)),
              label: Text('${a.type.label}: ${a.ingredient.name}'),
              tooltip: a.message,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => IngredientDetailPage(ingredientId: a.ingredient.id))),
            ),
          if (alerts.length > 6) Chip(label: Text('+${alerts.length - 6} more')),
        ]),
      );
}

IconData alertIcon(AlertType t) => switch (t) {
      AlertType.outOfStock => Icons.remove_shopping_cart_outlined,
      AlertType.lowStock => Icons.trending_down,
      AlertType.expired => Icons.event_busy,
      AlertType.expiring => Icons.schedule,
    };

Color alertColor(AlertType t) => switch (t) {
      AlertType.outOfStock || AlertType.expired => BBColors.error,
      AlertType.lowStock || AlertType.expiring => BBColors.warning,
    };

class StockStatusChip extends StatelessWidget {
  const StockStatusChip({super.key, required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      StockStatus.ok => BBColors.success,
      StockStatus.low => BBColors.warning,
      StockStatus.out => BBColors.error,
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

// ---------------------------------------------------------------------------
// Ingredient detail
// ---------------------------------------------------------------------------

class IngredientDetailPage extends ConsumerWidget {
  const IngredientDetailPage({super.key, required this.ingredientId});

  final String ingredientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(ingredientsProvider).value;
    final i = all?.where((x) => x.id == ingredientId).firstOrNull;
    if (i == null) {
      return Scaffold(appBar: AppBar(), body: const LoadingView());
    }
    final batches = ref.watch(stockBatchesProvider(i.id)).value ?? const [];
    final live = batches.where((b) => b.remaining > Decimal.zero).toList();
    void open(Widget dialog) => showDialog<void>(context: context, builder: (_) => dialog);

    return Scaffold(
      appBar: AppBar(title: Text(i.name), actions: [
        IconButton(
          tooltip: 'Edit ${i.name}',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => open(IngredientDialog(ingredient: i)),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 24, runSpacing: 12, children: [
          _Figure('On hand', qtyWithUnit(i.stock.quantity, i.baseUnit)),
          _Figure('Value', i.stock.value.format()),
          _Figure('Average cost', unitCostText(i)),
          _Figure('Minimum', qtyWithUnit(i.minStock, i.baseUnit)),
          if (i.purchaseUnit case final pu?)
            _Figure('Bought by', '${pu.name} = ${qtyWithUnit(pu.factor, i.baseUnit)}'),
          Align(alignment: Alignment.centerLeft, child: StockStatusChip(status: i.status)),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 8, children: [
          FilledButton.icon(
            icon: const Icon(Icons.add_box_outlined),
            label: const Text('Stock in'),
            onPressed: () => open(StockInDialog(ingredient: i)),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Count'),
            onPressed: () => open(CountDialog(ingredient: i)),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.delete_outline),
            label: const Text('Waste'),
            onPressed: () => open(WasteDialog(ingredient: i)),
          ),
        ]),
        if (i.tracksExpiry) ...[
          const SizedBox(height: 24),
          Text('Batches', style: Theme.of(context).textTheme.titleMedium),
          if (live.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No batches with stock left.', style: TextStyle(color: BBColors.muted)),
            ),
          for (final b in live)
            ListTile(
              dense: true,
              title: Text('${qtyWithUnit(b.remaining, i.baseUnit)} left of '
                  '${qtyWithUnit(b.received, i.baseUnit)}'),
              subtitle: Text('Received ${_dateFormat.format(b.receivedOn)}'),
              trailing: Text('Expires ${_dateFormat.format(b.expiryDate)}'),
            ),
        ],
        const SizedBox(height: 24),
        Text('History', style: Theme.of(context).textTheme.titleMedium),
        _MovementList(ingredientId: i.id, shrinkWrap: true),
      ]),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(color: BBColors.muted, fontSize: 12)),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ],
      );
}

class _MovementList extends ConsumerWidget {
  const _MovementList({required this.ingredientId, this.shrinkWrap = false});

  final String? ingredientId;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movements = ref.watch(stockMovementsProvider(ingredientId));
    final names = {
      for (final i in ref.watch(ingredientsProvider).value ?? const <Ingredient>[]) i.id: i,
    };
    return movements.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: '$e'),
      data: (list) {
        final shown = list.take(200).toList();
        if (shown.isEmpty) {
          return const EmptyView(icon: Icons.history, title: 'No stock movements yet');
        }
        return ListView.separated(
          shrinkWrap: shrinkWrap,
          physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
          itemCount: shown.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, n) {
            final m = shown[n];
            final i = names[m.ingredientId];
            final unit = i?.baseUnit ?? BaseUnit.pcs;
            final sign = m.quantity > Decimal.zero ? '+' : '';
            return ListTile(
              dense: true,
              title: Text([
                if (ingredientId == null) i?.name ?? '',
                m.type.label,
              ].where((s) => s.isNotEmpty).join(' · ')),
              subtitle: Text([
                _timeFormat.format(m.createdAt),
                if (m.reason.isNotEmpty) m.reason,
              ].join(' · ')),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$sign${qtyWithUnit(m.quantity, unit)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: m.quantity < Decimal.zero ? BBColors.error : BBColors.success)),
                  Text(m.cost.format(), style: const TextStyle(color: BBColors.muted, fontSize: 12)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

/// Shared shell: runs [action], shows its error, closes on success.
mixin _Submit<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final key = const Uuid().v4();
  var busy = false;
  String? error;

  Future<void> submit(Future<void> Function() action, {String? done}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.pop(context);
      if (done != null) messenger?.showSnackBar(SnackBar(content: Text(done)));
    } on InventoryException catch (e) {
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
}

class StockInDialog extends ConsumerStatefulWidget {
  const StockInDialog({super.key, required this.ingredient});

  final Ingredient ingredient;

  @override
  ConsumerState<StockInDialog> createState() => _StockInDialogState();
}

class _StockInDialogState extends ConsumerState<StockInDialog> with _Submit {
  final _qty = TextEditingController();
  final _cost = TextEditingController();
  final _supplier = TextEditingController();
  late bool _byPurchaseUnit = widget.ingredient.purchaseUnit != null;
  var _paidFrom = ExpensePaidFrom.cash;
  late DateTime? _expiry = widget.ingredient.tracksExpiry
      ? dateOnly(ref.read(clockProvider)()).add(const Duration(days: 7))
      : null;

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    _supplier.dispose();
    super.dispose();
  }

  Decimal? get _baseQty {
    final q = _parseQty(_qty.text);
    if (q == null || q <= Decimal.zero) return null;
    final pu = widget.ingredient.purchaseUnit;
    return _byPurchaseUnit && pu != null ? q * pu.factor : q;
  }

  String? get _preview {
    final base = _baseQty;
    final cost = Money.tryParse(_cost.text);
    if (base == null) return null;
    final unit = widget.ingredient.baseUnit;
    final each = cost == null
        ? ''
        : ' at RM ${(cost.value / base).toDecimal(scaleOnInfinitePrecision: 6).toStringAsFixed(unit == BaseUnit.pcs ? 2 : 4)} each';
    return '= ${qtyWithUnit(base, unit)}$each';
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.ingredient;
    final pu = i.purchaseUnit;
    return AlertDialog(
      title: Text('Stock in: ${i.name}'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('stock-quantity'),
                  controller: _qty,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Quantity (${_byPurchaseUnit && pu != null ? pu.name : i.baseUnit.symbol})'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (pu != null) ...[
                const SizedBox(width: 12),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: true, label: Text(pu.name)),
                    ButtonSegment(value: false, label: Text(i.baseUnit.symbol)),
                  ],
                  selected: {_byPurchaseUnit},
                  onSelectionChanged: (s) => setState(() => _byPurchaseUnit = s.first),
                ),
              ],
            ]),
            TextField(
              key: const ValueKey('stock-cost'),
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Total cost (RM)'),
              onChanged: (_) => setState(() {}),
            ),
            if (_preview case final p?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(p, style: const TextStyle(color: BBColors.muted)),
              ),
            const SizedBox(height: 8),
            DropdownButtonFormField<ExpensePaidFrom>(
              key: const ValueKey('stock-paid-from'),
              initialValue: _paidFrom,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Paid from'),
              items: [
                for (final p in ExpensePaidFrom.values)
                  DropdownMenuItem(value: p, child: Text(p.label)),
              ],
              onChanged: (v) => setState(() => _paidFrom = v ?? _paidFrom),
            ),
            TextField(
              key: const ValueKey('stock-supplier'),
              controller: _supplier,
              decoration: const InputDecoration(labelText: 'Supplier (optional)'),
            ),
            if (i.tracksExpiry) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text('Expires ${_dateFormat.format(_expiry!)}')),
                TextButton(
                  key: const ValueKey('stock-expiry'),
                  onPressed: () async {
                    final today = dateOnly(ref.read(clockProvider)());
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _expiry!,
                      firstDate: today.subtract(const Duration(days: 30)),
                      lastDate: today.add(const Duration(days: 730)),
                    );
                    if (picked != null) setState(() => _expiry = picked);
                  },
                  child: const Text('Change'),
                ),
              ]),
            ],
            errorText(),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: busy
              ? null
              : () {
                  final qty = _parseQty(_qty.text);
                  final cost = Money.tryParse(_cost.text);
                  if (qty == null || cost == null) {
                    setState(() => error = 'Enter the quantity and the total cost.');
                    return;
                  }
                  submit(
                    () => ref.read(inventoryServiceProvider).stockIn(
                          actor: ref.read(sessionProvider)!,
                          ingredientId: i.id,
                          quantity: qty,
                          inPurchaseUnits: _byPurchaseUnit && pu != null,
                          cost: cost,
                          paidFrom: _paidFrom,
                          supplier: _supplier.text,
                          expiryDate: _expiry,
                          idempotencyKey: key,
                        ),
                    done: 'Stock recorded.',
                  );
                },
          child: const Text('Record stock in'),
        ),
      ],
    );
  }
}

class CountDialog extends ConsumerStatefulWidget {
  const CountDialog({super.key, required this.ingredient});

  final Ingredient ingredient;

  @override
  ConsumerState<CountDialog> createState() => _CountDialogState();
}

class _CountDialogState extends ConsumerState<CountDialog> with _Submit {
  final _qty = TextEditingController();
  final _reason = TextEditingController(text: 'Stock count');

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.ingredient;
    final counted = _parseQty(_qty.text);
    final diff = counted == null ? null : counted - i.stock.quantity;
    return AlertDialog(
      title: Text('Count: ${i.name}'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('The books say ${qtyWithUnit(i.stock.quantity, i.baseUnit)}.'),
          TextField(
            key: const ValueKey('count-quantity'),
            controller: _qty,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Counted (${i.baseUnit.symbol})'),
            onChanged: (_) => setState(() {}),
          ),
          if (diff != null && diff != Decimal.zero)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                diff < Decimal.zero
                    ? '${qtyWithUnit(-diff, i.baseUnit)} missing; posted as shrinkage.'
                    : '${qtyWithUnit(diff, i.baseUnit)} more than the books; added at average cost.',
                style: const TextStyle(color: BBColors.muted),
              ),
            ),
          TextField(
            key: const ValueKey('count-reason'),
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
              : () {
                  if (counted == null) {
                    setState(() => error = 'Enter the counted quantity.');
                    return;
                  }
                  submit(
                    () => ref.read(inventoryServiceProvider).count(
                          actor: ref.read(sessionProvider)!,
                          ingredientId: i.id,
                          counted: counted,
                          reason: _reason.text,
                          idempotencyKey: key,
                        ),
                    done: 'Count saved.',
                  );
                },
          child: const Text('Save count'),
        ),
      ],
    );
  }
}

class WasteDialog extends ConsumerStatefulWidget {
  const WasteDialog({super.key, required this.ingredient});

  final Ingredient ingredient;

  @override
  ConsumerState<WasteDialog> createState() => _WasteDialogState();
}

class _WasteDialogState extends ConsumerState<WasteDialog> with _Submit {
  final _qty = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.ingredient;
    return AlertDialog(
      title: Text('Waste: ${i.name}'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            key: const ValueKey('waste-quantity'),
            controller: _qty,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Quantity thrown away (${i.baseUnit.symbol})'),
          ),
          TextField(
            key: const ValueKey('waste-reason'),
            controller: _reason,
            decoration: const InputDecoration(labelText: 'Reason', hintText: 'Spoilt, dropped, expired…'),
          ),
          errorText(),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: busy
              ? null
              : () {
                  final qty = _parseQty(_qty.text);
                  if (qty == null) {
                    setState(() => error = 'Enter the quantity.');
                    return;
                  }
                  submit(
                    () => ref.read(inventoryServiceProvider).waste(
                          actor: ref.read(sessionProvider)!,
                          ingredientId: i.id,
                          quantity: qty,
                          reason: _reason.text,
                          idempotencyKey: key,
                        ),
                    done: 'Waste recorded.',
                  );
                },
          child: const Text('Record waste'),
        ),
      ],
    );
  }
}

class IngredientDialog extends ConsumerStatefulWidget {
  const IngredientDialog({super.key, this.ingredient});

  final Ingredient? ingredient;

  @override
  ConsumerState<IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends ConsumerState<IngredientDialog> with _Submit {
  late final _i = widget.ingredient;
  late final _name = TextEditingController(text: _i?.name);
  late final _min = TextEditingController(text: _i == null ? '0' : formatQuantity(_i.minStock).replaceAll(',', ''));
  late final _reorder =
      TextEditingController(text: _i == null ? '0' : formatQuantity(_i.reorderQuantity).replaceAll(',', ''));
  late final _puName = TextEditingController(text: _i?.purchaseUnit?.name);
  late final _puFactor = TextEditingController(text: _i?.purchaseUnit?.factor.toString());
  late var _unit = _i?.baseUnit ?? BaseUnit.g;
  late var _account = _i?.account ?? InventoryAccount.food;
  late var _expiry = _i?.tracksExpiry ?? false;
  var _errors = <String, String>{};

  @override
  void dispose() {
    for (final c in [_name, _min, _reorder, _puName, _puFactor]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final min = _parseQty(_min.text);
    final reorder = _parseQty(_reorder.text);
    final errors = <String, String>{
      if (min == null) 'minStock': 'Enter a number.',
      if (reorder == null) 'reorderQuantity': 'Enter a number.',
    };
    PurchaseUnit? pu;
    if (_puName.text.trim().isNotEmpty || _puFactor.text.trim().isNotEmpty) {
      pu = PurchaseUnit(name: _puName.text, factor: _parseQty(_puFactor.text) ?? Decimal.zero);
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() => _errors = {});
    await submit(() async {
      try {
        await ref.read(inventoryServiceProvider).saveIngredient(
              actor: ref.read(sessionProvider)!,
              id: _i?.id,
              input: IngredientInput(
                name: _name.text,
                baseUnit: _unit,
                purchaseUnit: pu,
                account: _account,
                minStock: min!,
                reorderQuantity: reorder!,
                tracksExpiry: _expiry,
              ),
            );
      } on InventoryException catch (e) {
        if (mounted) setState(() => _errors = e.errors);
        rethrow;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final fixed = _i != null;
    return AlertDialog(
      title: Text(fixed ? 'Edit ingredient' : 'Add ingredient'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              key: const ValueKey('ingredient-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: 'Name', errorText: _errors['name']),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<BaseUnit>(
                  key: const ValueKey('ingredient-unit'),
                  initialValue: _unit,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: 'Counted in', helperText: fixed ? 'Fixed once created' : null),
                  items: [
                    for (final u in BaseUnit.values)
                      DropdownMenuItem(value: u, child: Text('${u.label} (${u.symbol})')),
                  ],
                  onChanged: fixed ? null : (v) => setState(() => _unit = v ?? _unit),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<InventoryAccount>(
                  key: const ValueKey('ingredient-account'),
                  initialValue: _account,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kind'),
                  items: [
                    for (final a in InventoryAccount.values)
                      DropdownMenuItem(value: a, child: Text(a.label)),
                  ],
                  onChanged: fixed ? null : (v) => setState(() => _account = v ?? _account),
                ),
              ),
            ]),
            Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('purchase-name'),
                  controller: _puName,
                  decoration: InputDecoration(
                      labelText: 'Bought by (optional)',
                      hintText: 'box (40), kg',
                      errorText: _errors['purchaseUnit']),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 130,
                child: TextField(
                  key: const ValueKey('purchase-factor'),
                  controller: _puFactor,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '${_unit.symbol} in one'),
                ),
              ),
            ]),
            Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('ingredient-min'),
                  controller: _min,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Low stock at (${_unit.symbol})', errorText: _errors['minStock']),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('ingredient-reorder'),
                  controller: _reorder,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Reorder (${_unit.symbol})', errorText: _errors['reorderQuantity']),
                ),
              ),
            ]),
            SwitchListTile(
              key: const ValueKey('ingredient-expiry'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Track expiry dates'),
              value: _expiry,
              onChanged: (v) => setState(() => _expiry = v),
            ),
            if (_errors.isEmpty) errorText(),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: busy ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
