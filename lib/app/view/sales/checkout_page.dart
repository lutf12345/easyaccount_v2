import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/shop/payment_method_model.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/sales/pos_view_model.dart';
import '../base_stateful_page.dart';
import '../shop/widgets/shop_labels.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/alert_dialog.dart';

/// The order and its payment: change quantities, discount, pay with one
/// method or split, cash given and change. Completing records the sale,
/// shows the receipt and pops back to the menu.
class CheckoutPage extends BaseStatefulPage {
  const CheckoutPage({super.key});

  /// Pushed over the Sell tab with the same [PosViewModel].
  static Future<void> open(BuildContext context) {
    final vm = context.read<PosViewModel>()..startCheckout();
    return Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(value: vm, child: const CheckoutPage()),
    ));
  }

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends BaseStatefulState<CheckoutPage> {
  ErrorModel? _urgentErrorObservable;

  /// Rebuilds amount fields when the payment lines change shape.
  int _paymentsVersion = 0;

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.checkoutTitle));

  String _rm(int cents) => 'RM ${Money.format(cents, Localizations.localeOf(context).toLanguageTag())}';

  Future<void> _complete() async {
    final vm = context.read<PosViewModel>();
    final change = vm.state.change;
    final res = await vm.checkout();
    final sale = res.data;
    if (!mounted || sale == null) return;
    vm.consumed();
    final l10n = context.l10n;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        icon: const Icon(Icons.check_circle, color: CustomColors.textSuccess, size: 48),
        title: l10n.saleDoneTitle(sale.saleNo),
        showCancelButton: false,
        confirmButtonText: l10n.posNewSale,
        onConfirmPressed: () => Navigator.of(dialogContext).pop(),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_rm(sale.total), style: Theme.of(context).textTheme.titleMedium),
            if (change > 0)
              Padding(
                padding: EdgeInsets.only(top: AppSizer.sp8),
                child: Text(l10n.changeLabel(_rm(change)),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<PosViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<PosViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<PosViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<PosViewModel>();
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;
    final mono = textTheme.labelLarge?.copyWith(fontFamily: FontFamily.robotoMono.family);
    final busy = state.isSaving;
    if (state.cart.isEmpty) return const SizedBox.shrink();

    Widget totalRow(String label, int cents, {bool bold = false}) => Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
          child: Row(children: [
            Expanded(child: Text(label, style: textTheme.labelLarge?.copyWith(fontWeight: bold ? FontWeight.w700 : null))),
            Text(_rm(cents), style: mono?.copyWith(fontWeight: bold ? FontWeight.w700 : null)),
          ]),
        );

    final hasCash = state.payments.any((p) => p.method.kind == PaymentKind.cash);
    final unused = [for (final m in state.methods) if (!state.payments.any((p) => p.method.id == m.id)) m];

    // Dr where each payment's money lands, Dr discount, Cr Sales.
    final entry = <EntryLine>[
      for (final p in state.payments)
        (account: state.accountOf(p.method.accountId)?.name ?? p.method.name, debit: p.amount, credit: 0),
      if (state.discount > 0) (account: state.accountByKey('sales_discount')?.name ?? '', debit: state.discount, credit: 0),
      (account: state.accountByKey('sales')?.name ?? '', debit: 0, credit: state.subtotal),
    ];

    return ListView(
      padding: EdgeInsets.all(AppSizer.sp16),
      children: [
        ResponsiveCenter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.cartTitle, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final (i, line) in state.cart.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(line.product.name, style: textTheme.labelLarge),
                      subtitle: Text(_rm(line.product.price), style: textTheme.labelMedium),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: busy ? null : () => vm.remove(line.product),
                        ),
                        Text('${line.qty}', style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: busy ? null : () => vm.add(line.product),
                        ),
                        SizedBox(width: AppSizer.sp70, child: Text(_rm(line.total), textAlign: TextAlign.right, style: mono)),
                      ]),
                    ),
                  ],
                ]),
              ),
              SizedBox(height: AppSizer.sp12),
              MoneyField(
                label: l10n.discountLabel,
                enabled: !busy,
                onChanged: (c) {
                  vm.setDiscount(c);
                  vm.startCheckout();
                  setState(() => _paymentsVersion++);
                },
              ),
              totalRow(l10n.subtotalLabel, state.subtotal),
              if (state.discount > 0) totalRow(l10n.discountLabel, -state.discount),
              totalRow(l10n.totalLabel, state.total, bold: true),
              const Divider(height: 24),
              if (state.total > 0) ...[
                LabeledField(
                  l10n.payWith,
                  isRequired: true,
                  child: Wrap(
                    spacing: AppSizer.sp8,
                    runSpacing: AppSizer.sp8,
                    children: [
                      for (final m in state.methods)
                        AppChoiceChip(
                          avatar: Icon(m.kind.icon, size: AppSizer.sp18),
                          label: Text(m.kind.label(context)),
                          selected: state.payments.length == 1 && state.payments.single.method.id == m.id,
                          onSelected: busy
                              ? null
                              : (_) {
                                  vm.payAllWith(m);
                                  setState(() => _paymentsVersion++);
                                },
                        ),
                    ],
                  ),
                ),
                if (state.payments.length > 1)
                  Padding(
                    padding: EdgeInsets.only(bottom: AppSizer.sp8),
                    child: Row(children: [
                      Icon(state.payments.first.method.kind.icon, color: CustomColors.iconPrimary),
                      SizedBox(width: AppSizer.sp8),
                      Expanded(child: Text(state.payments.first.method.kind.label(context), style: textTheme.labelLarge)),
                      Text(_rm(state.payments.first.amount), style: mono),
                    ]),
                  ),
                for (final (i, p) in state.payments.indexed)
                  if (i > 0)
                    Row(children: [
                      Expanded(
                        child: MoneyField(
                          key: ValueKey('pay-$_paymentsVersion-$i'),
                          label: p.method.kind.label(context),
                          initialCents: p.amount,
                          enabled: !busy,
                          onChanged: (c) => vm.setPaymentAmount(i, c),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: busy
                            ? null
                            : () {
                                vm.removePayment(i);
                                setState(() => _paymentsVersion++);
                              },
                      ),
                    ]),
                if (unused.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PopupMenuButton<PaymentMethodModel>(
                      enabled: !busy,
                      onSelected: (m) {
                        vm.addPayment(m);
                        setState(() => _paymentsVersion++);
                      },
                      itemBuilder: (_) => [
                        for (final m in unused) PopupMenuItem(value: m, child: Text(m.kind.label(context))),
                      ],
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSizer.sp8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.call_split, color: CustomColors.actionPrimaryDefault),
                          SizedBox(width: AppSizer.sp4),
                          Text(l10n.actionSplitPayment,
                              style: textTheme.labelLarge?.copyWith(color: CustomColors.actionPrimaryDefault)),
                        ]),
                      ),
                    ),
                  ),
                if (state.remaining != 0)
                  Text(
                    state.remaining > 0 ? l10n.remainingLabel(_rm(state.remaining)) : l10n.overpaidLabel(_rm(-state.remaining)),
                    style: textTheme.labelLarge?.copyWith(color: CustomColors.textCritcal),
                  ),
                if (hasCash) ...[
                  SizedBox(height: AppSizer.sp12),
                  MoneyField(label: l10n.cashGivenLabel, enabled: !busy, onChanged: vm.setTendered),
                  if (state.change > 0)
                    Text(l10n.changeLabel(_rm(state.change)),
                        style: textTheme.titleSmall?.copyWith(color: CustomColors.textSuccess)),
                ],
              ],
              SizedBox(height: AppSizer.sp16),
              AccountingEntryPanel(lines: entry),
              SizedBox(height: AppSizer.sp16),
              PrimaryButton(
                label: l10n.actionCompleteSale,
                isBusy: busy,
                onPressed: state.canCharge ? _complete : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
