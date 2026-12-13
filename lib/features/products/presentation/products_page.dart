import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/state_views.dart';
import '../../inventory/presentation/recipe_dialog.dart';
import '../../sales/application/pos_providers.dart';
import '../domain/product.dart';

/// Menu management: categories and products (PRD 4.2).
class ProductsPage extends ConsumerWidget {
  const ProductsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider);
    return menu.when(
      loading: () => const LoadingView(message: 'Loading menu…'),
      error: (e, _) => ErrorView(message: '$e', onRetry: () => ref.invalidate(menuProvider)),
      data: (m) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(spacing: 12, runSpacing: 8, children: [
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add product'),
              onPressed: m.categories.isEmpty
                  ? null
                  : () => showDialog<void>(
                        context: context,
                        builder: (_) => ProductDialog(menu: m),
                      ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('Add category'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const _CategoryDialog(),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          if (m.categories.isEmpty)
            const EmptyView(
              icon: Icons.lunch_dining_outlined,
              title: 'No categories yet',
              message: 'Add a category such as Beef Burgers, then add products to it.',
            ),
          for (final c in m.categories) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Row(children: [
                Text(c.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 8),
                Text(revenueAccountChoices[c.revenueAccountCode] ?? '',
                    style: const TextStyle(color: BBColors.muted)),
                IconButton(
                  tooltip: 'Rename ${c.name}',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _CategoryDialog(category: c),
                  ),
                ),
              ]),
            ),
            Card(
              child: Column(children: [
                for (final p in m.inCategory(c.id))
                  ListTile(
                    title: Text(p.name),
                    subtitle: RecipeCostLabel(product: p),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: 'Recipe for ${p.name}',
                        icon: const Icon(Icons.menu_book_outlined),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => RecipeDialog(product: p),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(p.sellingPrice.format(),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => ProductDialog(menu: m, product: p),
                    ),
                  ),
                if (m.inCategory(c.id).isEmpty)
                  const ListTile(title: Text('No products in this category.')),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class ProductDialog extends ConsumerStatefulWidget {
  const ProductDialog({super.key, required this.menu, this.product});

  final Menu menu;
  final Product? product;

  @override
  ConsumerState<ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends ConsumerState<ProductDialog> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _sku = TextEditingController(text: widget.product?.sku);
  late final _price = TextEditingController(text: widget.product?.sellingPrice.toApi());
  late final _cost = TextEditingController(text: widget.product?.costPrice?.toApi());
  late final _description = TextEditingController(text: widget.product?.description);
  late String? _categoryId = widget.product?.categoryId;
  late bool _available = widget.product?.isAvailable ?? true;
  var _errors = <String, String>{};
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _sku, _price, _cost, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = Money.tryParse(_price.text);
    final cost = _cost.text.trim().isEmpty ? null : Money.tryParse(_cost.text);
    final local = <String, String>{
      if (price == null) 'sellingPrice': 'Enter a price, e.g. 13.90.',
      if (_cost.text.trim().isNotEmpty && cost == null) 'costPrice': 'Enter a cost, e.g. 5.20.',
      if (_categoryId == null) 'categoryId': 'Choose a category.',
    };
    if (local.isNotEmpty) {
      setState(() => _errors = local);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(productRepositoryProvider).saveProduct(
            ProductInput(
              categoryId: _categoryId!,
              name: _name.text,
              sku: _sku.text,
              description: _description.text,
              sellingPrice: price!,
              costPrice: cost,
              isAvailable: _available,
              trackInventory: widget.product?.trackInventory ?? false,
            ),
            id: widget.product?.id,
          );
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) Navigator.pop(context);
    } on ProductValidationException catch (e) {
      setState(() {
        _busy = false;
        _errors = e.errors;
      });
    }
  }

  Future<void> _delete() async {
    final p = widget.product!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${p.name}?'),
        content: const Text('A product that has been sold is archived instead, '
            'so past sales still show it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true) return;
    final outcome = await ref.read(productRepositoryProvider).deleteProduct(p.id);
    ref.read(dataRevisionProvider.notifier).bump();
    if (!mounted) return;
    Navigator.pop(context);
    showResultSnackBar(context,
        outcome == DeleteOutcome.deleted ? '${p.name} deleted.' : '${p.name} archived.');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product == null ? 'Add product' : 'Edit product'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('product-name'),
              controller: _name,
              decoration: InputDecoration(labelText: 'Name', errorText: _errors['name']),
            ),
            TextField(
              key: const ValueKey('product-sku'),
              controller: _sku,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: 'SKU', errorText: _errors['sku']),
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const ValueKey('product-category'),
              initialValue: _categoryId,
              decoration: InputDecoration(
                  labelText: 'Category', errorText: _errors['categoryId']),
              items: [
                for (final c in widget.menu.categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            TextField(
              key: const ValueKey('product-price'),
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText: 'Selling price (RM)', errorText: _errors['sellingPrice']),
            ),
            TextField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Cost price (RM, optional)',
                helperText: 'An estimate until recipes arrive with Inventory.',
                errorText: _errors['costPrice'],
              ),
            ),
            TextField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available to sell'),
              value: _available,
              onChanged: (v) => setState(() => _available = v),
            ),
          ]),
        ),
      ),
      actions: [
        if (widget.product != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: BBColors.error),
            onPressed: _busy ? null : _delete,
            child: const Text('Remove'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
      ],
    );
  }
}

class _CategoryDialog extends ConsumerStatefulWidget {
  const _CategoryDialog({this.category});

  final ProductCategory? category;

  @override
  ConsumerState<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends ConsumerState<_CategoryDialog> {
  late final _name = TextEditingController(text: widget.category?.name);
  late String _code = widget.category?.revenueAccountCode ?? '4000';
  var _errors = <String, String>{};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await ref.read(productRepositoryProvider).saveCategory(
          id: widget.category?.id, name: _name.text, revenueAccountCode: _code);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) Navigator.pop(context);
    } on ProductValidationException catch (e) {
      setState(() => _errors = e.errors);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.category == null ? 'Add category' : 'Edit category'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(labelText: 'Name', errorText: _errors['name']),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _code,
            decoration: const InputDecoration(
              labelText: 'Sales are recorded as',
              helperText: 'The revenue account in the books.',
            ),
            items: [
              for (final e in revenueAccountChoices.entries)
                DropdownMenuItem(value: e.key, child: Text('${e.value} (${e.key})')),
            ],
            onChanged: (v) => setState(() => _code = v ?? _code),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
