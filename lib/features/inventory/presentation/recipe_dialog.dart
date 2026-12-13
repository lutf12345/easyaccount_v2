import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/money/money.dart';
import '../../products/domain/product.dart';
import '../application/inventory_providers.dart';
import '../domain/inventory.dart';

/// "Cost RM 3.84 · food cost 27.6% · margin 72.4%".
String recipeCostSummary(RecipeCost c) => [
      'Cost ${c.total.format()}',
      if (c.foodCostPercent case final p?) 'food cost $p%',
      if (c.marginPercent case final m?) 'margin $m%',
    ].join(' · ');

class _Line {
  _Line({this.ingredientId, String qty = '', String waste = ''})
      : qty = TextEditingController(text: qty),
        waste = TextEditingController(text: waste);

  String? ingredientId;
  final TextEditingController qty;
  final TextEditingController waste;

  void dispose() {
    qty.dispose();
    waste.dispose();
  }
}

/// Edits a product's recipe with its live cost and margin. Saving creates
/// a new version; earlier sales keep the version they used.
class RecipeDialog extends ConsumerStatefulWidget {
  const RecipeDialog({super.key, required this.product});

  final Product product;

  @override
  ConsumerState<RecipeDialog> createState() => _RecipeDialogState();
}

class _RecipeDialogState extends ConsumerState<RecipeDialog> {
  List<_Line>? _lines;
  int? _version;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipe = await ref.read(inventoryServiceProvider).activeRecipe(widget.product.id);
    if (!mounted) return;
    setState(() {
      _version = recipe?.version;
      _lines = recipe == null
          ? [_Line()]
          : [
              for (final l in recipe.lines)
                _Line(
                  ingredientId: l.ingredientId,
                  qty: l.quantity.toString(),
                  waste: l.wastePercent?.toString() ?? '',
                ),
            ];
    });
  }

  @override
  void dispose() {
    for (final l in _lines ?? const <_Line>[]) {
      l.dispose();
    }
    super.dispose();
  }

  /// Cost from what is typed now, at current average costs.
  RecipeCost? _liveCost(Map<String, Ingredient> byId) {
    var exact = Decimal.zero;
    final rows = <({Ingredient ingredient, Decimal quantity, Money cost})>[];
    for (final l in _lines ?? const <_Line>[]) {
      final i = byId[l.ingredientId];
      final q = Decimal.tryParse(l.qty.text.trim());
      if (i == null || q == null || q <= Decimal.zero) continue;
      final used = RecipeLine(
              ingredientId: i.id, quantity: q, wastePercent: Decimal.tryParse(l.waste.text.trim()))
          .quantityUsed;
      final c = used * i.stock.averageCost;
      exact += c;
      rows.add((ingredient: i, quantity: used, cost: Money(c).rounded()));
    }
    if (rows.isEmpty) return null;
    return RecipeCost(lines: rows, total: Money(exact).rounded(), sellingPrice: widget.product.sellingPrice);
  }

  Future<void> _save() async {
    final lines = <RecipeLine>[];
    for (final l in _lines!) {
      final q = Decimal.tryParse(l.qty.text.trim());
      final w = l.waste.text.trim().isEmpty ? null : Decimal.tryParse(l.waste.text.trim());
      if (l.waste.text.trim().isNotEmpty && w == null) {
        setState(() => _error = 'Enter waste as a number of percent, or leave it empty.');
        return;
      }
      if (l.ingredientId == null || q == null) {
        setState(() => _error = 'Choose an ingredient and a quantity on every line.');
        return;
      }
      lines.add(RecipeLine(ingredientId: l.ingredientId!, quantity: q, wastePercent: w));
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await ref.read(inventoryServiceProvider).saveRecipe(
          actor: ref.read(sessionProvider)!, productId: widget.product.id, lines: lines);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.pop(context);
      messenger?.showSnackBar(
          SnackBar(content: Text('Saved recipe version ${saved.version} for ${widget.product.name}.')));
    } on InventoryException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = ref.watch(ingredientsProvider).value ?? const <Ingredient>[];
    final byId = {for (final i in ingredients) i.id: i};
    final lines = _lines;
    final cost = _liveCost(byId);
    return AlertDialog(
      title: Text('Recipe: ${widget.product.name}'),
      content: SizedBox(
        width: 560,
        child: lines == null
            ? const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    _version == null
                        ? 'No recipe yet. Sales of this product will not use stock until you add one.'
                        : 'Version $_version. Saving makes a new version; past sales keep theirs.',
                    style: const TextStyle(color: BBColors.muted),
                  ),
                  const SizedBox(height: 8),
                  for (var n = 0; n < lines.length; n++)
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(
                        flex: 5,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('recipe-ingredient-$n'),
                          initialValue: lines[n].ingredientId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Ingredient'),
                          items: [
                            for (final i in ingredients)
                              DropdownMenuItem(value: i.id, child: Text(i.name, overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (v) => setState(() => lines[n].ingredientId = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          key: ValueKey('recipe-qty-$n'),
                          controller: lines[n].qty,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                              labelText: 'Qty', suffixText: byId[lines[n].ingredientId]?.baseUnit.symbol),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          key: ValueKey('recipe-waste-$n'),
                          controller: lines[n].waste,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Waste', suffixText: '%'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove line',
                        icon: const Icon(Icons.close),
                        onPressed: lines.length == 1
                            ? null
                            : () => setState(() => lines.removeAt(n).dispose()),
                      ),
                    ]),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add ingredient'),
                      onPressed: () => setState(() => lines.add(_Line())),
                    ),
                  ),
                  const Divider(),
                  Text(
                    cost == null
                        ? 'Selling price ${widget.product.sellingPrice.format()}'
                        : recipeCostSummary(cost),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const Text('At current average ingredient costs.',
                      style: TextStyle(color: BBColors.muted, fontSize: 12)),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!, style: const TextStyle(color: BBColors.error)),
                    ),
                ]),
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
            onPressed: _busy || lines == null ? null : _save, child: const Text('Save recipe')),
      ],
    );
  }
}

/// "cost RM 3.84 · food cost 27.6%" under a product, from its recipe.
class RecipeCostLabel extends ConsumerWidget {
  const RecipeCostLabel({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cost = ref.watch(recipeCostProvider(product.id)).value;
    final text = [
      product.sku,
      if (cost != null) 'cost ${cost.total.format()}',
      if (cost?.foodCostPercent case final p?) 'food cost $p%',
      if (cost == null) 'no recipe',
      if (!product.isAvailable) 'not available',
    ].join(' · ');
    return Text(text);
  }
}
