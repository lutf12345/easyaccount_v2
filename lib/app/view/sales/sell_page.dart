import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/sales/sales_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/sales/pos_view_model.dart';
import '../base_stateful_page.dart';
import '../shop/widgets/shop_labels.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/money_field.dart';
import '../widgets/with_controllers.dart';
import 'checkout_page.dart';
import 'menu_page.dart';
import 'widgets/sales_labels.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/alert_dialog.dart';
import '../widgets/app_menu.dart';

enum _SellAction { menu, cardPayout }

/// The Sell tab: tap products to build the order, then charge. "Today's
/// sales" lists what was sold, with cancel and refund.
class SellPage extends StatelessWidget {
  const SellPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => PosViewModel(companyId: context.read<CompanyViewModel>().state.company?.id ?? ''),
        child: const SellView(),
      );
}

/// Reads [PosViewModel] from above.
class SellView extends BaseStatefulPage {
  const SellView({super.key});

  @override
  State<SellView> createState() => _SellViewState();
}

class _SellViewState extends BaseStatefulState<SellView> {
  ErrorModel? _urgentErrorObservable;
  bool _showToday = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PosViewModel>().start();
    });
    MenuPage.closed.addListener(_reloadMenu);
  }

  @override
  void dispose() {
    MenuPage.closed.removeListener(_reloadMenu);
    super.dispose();
  }

  void _reloadMenu() {
    if (mounted) context.read<PosViewModel>().start();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  bool get _canEdit => context.read<CompanyViewModel>().state.can(Permission.sell);
  bool get _canUndo => context.read<CompanyViewModel>().state.can(Permission.undoSale);
  bool _can(Permission p) => context.read<CompanyViewModel>().state.can(p);

  String _rm(int cents) => 'RM ${Money.format(cents, Localizations.localeOf(context).toLanguageTag())}';

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.navSell),
        actions: [
          if (_can(Permission.menu) || _can(Permission.pay))
            AppMenu<_SellAction>(
              iconColor: CustomColors.baseSurface,
              onSelected: (a) => switch (a) {
                _SellAction.menu => _editMenu(),
                _SellAction.cardPayout => _cardPayout(),
              },
              items: [
                if (_can(Permission.menu)) AppMenuItem(_SellAction.menu, context.l10n.actionEditMenu),
                if (_can(Permission.pay)) AppMenuItem(_SellAction.cardPayout, context.l10n.cardPayoutTitle),
              ],
            ),
        ],
      );

  // Closing the menu reloads Sell through [MenuPage.closed].
  Future<void> _editMenu() => MenuPage.open(context);

  @override
  Widget body() {
    _urgentErrorObservable = context.select<PosViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<PosViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      // The checkout page shows its own errors while it is open.
      if (ModalRoute.of(context)?.isCurrent != true) return;
      showErrorAlertDialog<void>(response: response);
      context.read<PosViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<PosViewModel>();
    final state = vm.state;

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp12, AppSizer.sp16, 0),
              child: ResponsiveCenter(
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: false, icon: const Icon(Icons.point_of_sale), label: Text(l10n.posNewSale)),
                    ButtonSegment(value: true, icon: const Icon(Icons.receipt_outlined), label: Text(l10n.posToday)),
                  ],
                  selected: {_showToday},
                  onSelectionChanged: (s) => setState(() => _showToday = s.first),
                ),
              ),
            ),
            Expanded(child: _showToday ? _today(vm) : _menu(vm)),
            if (!_showToday && state.cart.isNotEmpty) _cartBar(vm),
          ],
        ),
        if (state.isLoading || state.isSaving) buildLoadingIndicator(),
      ],
    );
  }

  Widget _menu(PosViewModel vm) {
    final l10n = context.l10n;
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;
    if (state.products.isEmpty && !state.isLoading) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.noProductsYet, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
          if (_canEdit)
            TextButton.icon(
                onPressed: _editMenu, icon: const Icon(Icons.restaurant_menu), label: Text(l10n.actionEditMenu)),
        ]),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: AppSizer.sp56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16, vertical: AppSizer.sp8),
            children: [
              AppChoiceChip(
                label: Text(l10n.allCategories),
                selected: state.categoryId == null,
                onSelected: (_) => vm.showCategory(null),
              ),
              for (final c in state.categories)
                if (state.products.any((p) => p.categoryId == c.id))
                  Padding(
                    padding: EdgeInsets.only(left: AppSizer.sp8),
                    child: AppChoiceChip(
                      label: Text(c.label(context)),
                      selected: state.categoryId == c.id,
                      onSelected: (_) => vm.showCategory(c.id),
                    ),
                  ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: EdgeInsets.fromLTRB(AppSizer.sp16, 0, AppSizer.sp16, AppSizer.sp16),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisExtent: AppSizer.sp96,
              crossAxisSpacing: AppSizer.sp8,
              mainAxisSpacing: AppSizer.sp8,
            ),
            itemCount: state.menu.length,
            itemBuilder: (context, i) {
              final p = state.menu[i];
              final qty = state.qtyOf(p.id);
              return Card(
                margin: EdgeInsets.zero,
                color: qty > 0 ? CustomColors.surfacePrimarySubdued : null,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _canEdit ? () => vm.add(p) : null,
                  onLongPress: qty > 0 ? () => vm.remove(p) : null,
                  child: Padding(
                    padding: EdgeInsets.all(AppSizer.sp12),
                    child: Stack(children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: textTheme.labelLarge),
                          Text(_rm(p.price),
                              style: textTheme.labelMedium?.copyWith(fontFamily: FontFamily.robotoMono.family)),
                        ],
                      ),
                      if (qty > 0)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: AppSizer.sp14,
                            backgroundColor: CustomColors.actionPrimaryDefault,
                            child: Text('$qty',
                                style:
                                    textTheme.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                          ),
                        ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _cartBar(PosViewModel vm) {
    final l10n = context.l10n;
    final state = vm.state;
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp8, AppSizer.sp16, AppSizer.sp8),
        decoration: const BoxDecoration(
          color: CustomColors.surfaceDefault,
          border: Border(top: BorderSide(color: CustomColors.borderDefaultSub)),
        ),
        child: Row(children: [
          TextButton(onPressed: vm.clearCart, child: Text(l10n.actionClearCart)),
          Expanded(
            child: Text(l10n.cartItems(state.itemCount), textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
          ),
          Flexible(
            flex: 2,
            child: FilledButton(
              onPressed: () => CheckoutPage.open(context),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.actionCharge(_rm(state.total)))),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _today(PosViewModel vm) {
    final l10n = context.l10n;
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return RefreshIndicator(
      onRefresh: vm.loadToday,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(AppSizer.sp16),
        children: [
          ResponsiveCenter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.posTodayTotal(_rm(state.todayTotal)),
                    style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                SizedBox(height: AppSizer.sp8),
                if (state.todaySales.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(AppSizer.sp24),
                    child: Text(l10n.posTodayEmpty,
                        textAlign: TextAlign.center,
                        style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                  )
                else
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (final (i, s) in state.todaySales.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        _saleTile(s, locale, onTap: () => _saleDetails(s)),
                      ],
                    ]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _saleTile(SaleModel s, String locale, {VoidCallback? onTap}) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final undone = !s.isCompleted;
    final methods = [
      for (final p in s.payments) context.read<PosViewModel>().state.methodOf(p.paymentMethodId)?.kind.label(context),
    ].whereType<String>();
    return ListTile(
      onTap: onTap,
      title: Text(l10n.saleNo(s.saleNo),
          style: textTheme.labelLarge?.copyWith(decoration: undone ? TextDecoration.lineThrough : null)),
      subtitle: Text(
        [
          DateFormat.jm(locale).format(s.soldAt),
          l10n.cartItems(s.itemCount),
          ...methods,
          if (s.status.label(context) case final status?) status,
        ].join(' · '),
        style: textTheme.labelMedium?.copyWith(color: undone ? CustomColors.textCritcal : CustomColors.textSecondary),
      ),
      trailing: Text(
        _rm(s.total),
        style: textTheme.labelLarge?.copyWith(
          fontFamily: FontFamily.robotoMono.family,
          fontWeight: FontWeight.w700,
          decoration: undone ? TextDecoration.lineThrough : null,
          color: undone ? CustomColors.textDisabled : null,
        ),
      ),
    );
  }

  void _saleDetails(SaleModel s) {
    final vm = context.read<PosViewModel>();
    final state = vm.state;
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final entry = <EntryLine>[
      for (final p in s.payments) (account: state.accountOf(p.accountId)?.name ?? '', debit: p.amount, credit: 0),
      if (s.discount > 0) (account: state.accountByKey('sales_discount')?.name ?? '', debit: s.discount, credit: 0),
      (account: state.accountByKey('sales')?.name ?? '', debit: 0, credit: s.subtotal),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSizer.sp16, 0, AppSizer.sp16, AppSizer.sp16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _saleTile(s, locale),
              for (final i in s.items)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16, vertical: AppSizer.sp2),
                  child: Row(children: [
                    Expanded(child: Text('${i.qty} × ${i.name}', style: textTheme.labelMedium)),
                    Text(_rm(i.lineTotal),
                        style: textTheme.labelMedium?.copyWith(fontFamily: FontFamily.robotoMono.family)),
                  ]),
                ),
              if (s.discount > 0)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16, vertical: AppSizer.sp2),
                  child: Row(children: [
                    Expanded(child: Text(l10n.discountLabel, style: textTheme.labelMedium)),
                    Text(_rm(-s.discount), style: textTheme.labelMedium),
                  ]),
                ),
              if (s.undoReason case final reason?)
                Padding(
                  padding: EdgeInsets.all(AppSizer.sp16),
                  child: Text('${s.status.label(context)}: $reason',
                      style: textTheme.labelMedium?.copyWith(color: CustomColors.textCritcal)),
                ),
              SizedBox(height: AppSizer.sp8),
              AccountingEntryPanel(lines: entry),
              if (_canUndo && s.isCompleted)
                Wrap(spacing: AppSizer.sp8, children: [
                  if (s.total > 0)
                    OutlinedButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _refund(s);
                      },
                      child: Text(l10n.actionRefundSale),
                    ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _void(s);
                    },
                    child: Text(l10n.actionVoidSale, style: const TextStyle(color: CustomColors.textCritcal)),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  /// Asks for a reason (and for a refund, where the money came from).
  Future<(String, String?)?> _askReason({
    required String title,
    required String message,
    bool chooseAccount = false,
  }) async {
    final l10n = context.l10n;
    final accounts = context.read<PosViewModel>().state.cashAccounts;
    final key = GlobalKey<FormState>();
    var accountId = accounts.where((a) => a.systemKey == 'cash_drawer').firstOrNull?.id ?? accounts.firstOrNull?.id;
    return showDialog<(String, String?)>(
      context: context,
      builder: (dialogContext) => WithControllers(
        initial: const [''],
        builder: (dialogContext, c) => StatefulBuilder(
          builder: (dialogContext, setLocal) => AppAlertDialog(
            title: title,
            description: message,
            content: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (chooseAccount) ...[
                    Text(l10n.refundFrom, style: Theme.of(context).textTheme.labelMedium),
                    Wrap(spacing: AppSizer.sp8, children: [
                      for (final a in accounts)
                        AppChoiceChip(
                          label: Text(a.name),
                          selected: a.id == accountId,
                          onSelected: (_) => setLocal(() => accountId = a.id),
                        ),
                    ]),
                    SizedBox(height: AppSizer.sp12),
                  ],
                  CustomTextFormField(
                    l10n.reasonLabel,
                    isRequired: true,
                    controller: c[0],
                    maxLength: 300,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => (v ?? '').trim().isEmpty ? l10n.validationRequired : null,
                    marginBottom: 0,
                  ),
                ],
              ),
            ),
            cancelButtonText: l10n.actionBack,
            confirmButtonTheme: ExpandedButtonTheme.error,
            onConfirmPressed: () {
              if (key.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop((c[0].text.trim(), accountId));
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> _void(SaleModel s) async {
    final l10n = context.l10n;
    final answer = await _askReason(title: l10n.voidSaleTitle, message: l10n.voidSaleMessage);
    if (answer == null || !mounted) return;
    await context.read<PosViewModel>().voidSale(s, answer.$1);
  }

  Future<void> _refund(SaleModel s) async {
    final l10n = context.l10n;
    final answer = await _askReason(
      title: l10n.refundTitle,
      message: l10n.refundMessage(_rm(s.total)),
      chooseAccount: true,
    );
    final accountId = answer?.$2;
    if (answer == null || accountId == null || !mounted) return;
    await context.read<PosViewModel>().refundSale(s, answer.$1, accountId);
  }

  Future<void> _cardPayout() async {
    final l10n = context.l10n;
    final vm = context.read<PosViewModel>();
    final banks = vm.state.cashAccounts;
    var accountId = banks.where((a) => a.systemKey == 'bank').firstOrNull?.id ?? banks.firstOrNull?.id;
    var received = 0, fee = 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AppAlertDialog(
          title: l10n.cardPayoutTitle,
          description: l10n.cardPayoutHint,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MoneyField(
                  label: l10n.cardPayoutReceived, isRequired: true, onChanged: (c) => setLocal(() => received = c)),
              MoneyField(label: l10n.cardPayoutFee, onChanged: (c) => setLocal(() => fee = c)),
              Text(l10n.cardPayoutInto, style: Theme.of(context).textTheme.labelMedium),
              Wrap(spacing: AppSizer.sp8, children: [
                for (final a in banks)
                  AppChoiceChip(
                    label: Text(a.name),
                    selected: a.id == accountId,
                    onSelected: (_) => setLocal(() => accountId = a.id),
                  ),
              ]),
            ],
          ),
          confirmButtonText: l10n.actionSave,
          confirmEnabled: received + fee > 0 && accountId != null,
        ),
      ),
    );
    final bank = accountId;
    if (ok != true || bank == null || !mounted) return;
    final res = await vm.cardPayout(received: received, fee: fee, bankAccountId: bank);
    if (mounted && res.isComplete) showSnackBarMessage(l10n.cardPayoutSaved);
  }
}
