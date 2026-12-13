import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/money/money.dart';
import '../../../core/ui/state_views.dart';
import '../../products/domain/product.dart';
import '../application/pos_providers.dart';
import '../domain/sale.dart';
import '../domain/sale_calculator.dart';
import 'payment_dialog.dart';
import 'receipt_dialog.dart';

/// The register: product tiles on the left, the cart on the right. On a
/// phone the cart opens from a bar at the bottom.
class PosView extends ConsumerStatefulWidget {
  const PosView({super.key});

  @override
  ConsumerState<PosView> createState() => _PosViewState();
}

class _PosViewState extends ConsumerState<PosView> {
  String? _categoryId;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    // Keep the cart in step with menu edits made while it is open.
    ref.listen(menuProvider, (_, next) {
      if (next case AsyncData(:final value)) {
        ref.read(cartProvider.notifier).reprice(value.products);
      }
    });
    final menu = ref.watch(menuProvider);
    return menu.when(
      loading: () => const LoadingView(message: 'Loading menu…'),
      error: (e, _) =>
          ErrorView(message: '$e', onRetry: () => ref.invalidate(menuProvider)),
      data: (m) => LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 840;
        final products = _ProductGrid(
          menu: m,
          categoryId: _categoryId,
          query: _query,
          onCategory: (id) => setState(() => _categoryId = id),
          onQuery: (q) => setState(() => _query = q),
        );
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: products),
              const VerticalDivider(width: 1),
              const SizedBox(width: 380, child: CartPanel()),
            ],
          );
        }
        return Column(children: [Expanded(child: products), const _CartBar()]);
      }),
    );
  }
}

class _ProductGrid extends ConsumerWidget {
  const _ProductGrid({
    required this.menu,
    required this.categoryId,
    required this.query,
    required this.onCategory,
    required this.onQuery,
  });

  final Menu menu;
  final String? categoryId;
  final String query;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final q = query.trim().toLowerCase();
    final products = menu
        .inCategory(categoryId)
        .where((p) =>
            q.isEmpty || p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search menu or SKU',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: onQuery,
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: categoryId == null,
                onSelected: (_) => onCategory(null),
              ),
              for (final c in menu.categories) ...[
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(c.name),
                  selected: categoryId == c.id,
                  onSelected: (_) => onCategory(c.id),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: products.isEmpty
              ? const EmptyView(
                  icon: Icons.lunch_dining_outlined,
                  title: 'No products here',
                  message: 'Add products on the Products page.',
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 170,
                    mainAxisExtent: 104,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    return _ProductTile(
                      product: p,
                      inCart: cart.quantityOf(p.id),
                      onTap: p.isAvailable
                          ? () => ref.read(cartProvider.notifier).add(p, menu.categoryOf(p)!)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product, required this.inCart, required this.onTap});

  final Product product;
  final int inCart;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      key: ValueKey('product-${product.sku}'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: inCart > 0 ? BBColors.orange : BBColors.border, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall
                        ?.copyWith(color: onTap == null ? BBColors.muted : null)),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      onTap == null ? 'Sold out' : product.sellingPrice.format(),
                      style: text.labelLarge?.copyWith(
                          color: onTap == null ? BBColors.muted : BBColors.charcoal,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (inCart > 0)
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: BBColors.orange,
                      child: Text('$inCart',
                          style: const TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Phone only: shows the cart size and total, and opens the cart.
class _CartBar extends ConsumerWidget {
  const _CartBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    if (cart.isEmpty) return const SizedBox.shrink();
    final t = totalsFor(cart, ref.watch(taxSettingsProvider));
    final label = 'View cart (${cart.itemCount})'
        '${t.totals == null ? '' : ' · ${t.totals!.total.format()}'}';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.shopping_bag_outlined),
          label: Text(label),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: CartPanel()),
          ),
        ),
      ),
    );
  }
}

/// Cart lines, totals and the Charge button.
class CartPanel extends ConsumerWidget {
  const CartPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final tax = ref.watch(taxSettingsProvider);
    final controller = ref.read(cartProvider.notifier);
    final text = Theme.of(context).textTheme;
    final t = totalsFor(cart, tax);

    return Material(
      color: BBColors.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
            child: Row(children: [
              Expanded(child: Text('Current order', style: text.titleMedium)),
              if (!cart.isEmpty)
                TextButton(onPressed: controller.clear, child: const Text('Clear')),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: cart.isEmpty
                ? const EmptyView(
                    icon: Icons.shopping_bag_outlined,
                    title: 'Cart is empty',
                    message: 'Tap a product to add it.',
                  )
                : ListView(
                    children: [
                      for (final l in cart.lines)
                        ListTile(
                          dense: true,
                          title: Text(l.productName),
                          subtitle: Text(l.unitPrice.format()),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              tooltip: 'One less',
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () =>
                                  controller.setQuantity(l.productId, l.quantity - 1),
                            ),
                            Text('${l.quantity}', style: text.titleSmall),
                            IconButton(
                              tooltip: 'One more',
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () =>
                                  controller.setQuantity(l.productId, l.quantity + 1),
                            ),
                          ]),
                        ),
                    ],
                  ),
          ),
          if (!cart.isEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (t.totals case final s?) ...[
                    _Row('Subtotal', s.subtotal.format()),
                    if (!s.discount.isZero) _Row('Discount', '-${s.discount.format()}'),
                    if (tax.enabled)
                      _Row('SST ${tax.ratePercent}%${tax.pricesIncludeTax ? ' (included)' : ''}',
                          s.tax.format()),
                  ],
                  if (t.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(t.error!, style: const TextStyle(color: BBColors.error)),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.sell_outlined),
                      label: Text(cart.discount.type == DiscountType.none
                          ? 'Add discount'
                          : 'Change discount'),
                      onPressed: () => _editDiscount(context, ref),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const ValueKey('charge'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: t.totals == null ? null : () => _charge(context, ref),
                    child: Text(t.totals == null
                        ? 'Charge'
                        : 'Charge ${t.totals!.total.format()}'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _charge(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    final inSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final sale = await showDialog<Sale>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PaymentDialog(),
    );
    if (sale == null) return;
    ref.read(cartProvider.notifier).clear();
    // Close the phone cart sheet, if open, before showing the receipt.
    if (inSheet) navigator.pop();
    if (!navigator.mounted) return;
    await showDialog<void>(
      context: navigator.context,
      builder: (_) => ReceiptDialog(sale: sale),
    );
  }

  Future<void> _editDiscount(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<OrderDiscount>(
      context: context,
      builder: (_) => _DiscountDialog(current: ref.read(cartProvider).discount),
    );
    if (result != null) ref.read(cartProvider.notifier).setDiscount(result);
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value),
        ]),
      );
}

class _DiscountDialog extends StatefulWidget {
  const _DiscountDialog({required this.current});

  final OrderDiscount current;

  @override
  State<_DiscountDialog> createState() => _DiscountDialogState();
}

class _DiscountDialogState extends State<_DiscountDialog> {
  late DiscountType _type =
      widget.current.type == DiscountType.none ? DiscountType.fixed : widget.current.type;
  late final _value = TextEditingController(
    text: widget.current.amount?.toApi() ?? widget.current.percent?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _apply() {
    final raw = _value.text.trim();
    if (_type == DiscountType.fixed) {
      final m = Money.tryParse(raw);
      if (m == null || m.isNegative || m.rounded() != m) {
        setState(() => _error = 'Enter an amount in RM, e.g. 5.00.');
        return;
      }
      Navigator.pop(context, OrderDiscount.fixed(m));
    } else {
      final p = Decimal.tryParse(raw);
      if (p == null || p < Decimal.zero || p > Decimal.fromInt(100)) {
        setState(() => _error = 'Enter a percentage from 0 to 100.');
        return;
      }
      Navigator.pop(context, OrderDiscount.percent(p));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Order discount'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        SegmentedButton<DiscountType>(
          segments: const [
            ButtonSegment(value: DiscountType.fixed, label: Text('RM off')),
            ButtonSegment(value: DiscountType.percent, label: Text('% off')),
          ],
          selected: {_type},
          onSelectionChanged: (s) => setState(() => _type = s.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _value,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _type == DiscountType.fixed ? 'Amount (RM)' : 'Percent',
            errorText: _error,
          ),
          onSubmitted: (_) => _apply(),
        ),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, OrderDiscount.none),
          child: const Text('Remove discount'),
        ),
        FilledButton(onPressed: _apply, child: const Text('Apply')),
      ],
    );
  }
}
