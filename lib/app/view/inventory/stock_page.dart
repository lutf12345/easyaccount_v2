import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/inventory/inventory_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/inventory/stock_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import '../widgets/with_controllers.dart';
import 'buy_stock_page.dart';
import 'stock_count_page.dart';
import 'widgets/inventory_widgets.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/alert_dialog.dart';

enum _StockAction { count, addItem, paySupplier }

/// The Stock tab: what the shop has, what is running low, what it is worth
/// and what is owed to suppliers.
class StockPage extends StatelessWidget {
  const StockPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => StockViewModel(companyId: context.read<CompanyViewModel>().state.company?.id ?? ''),
        child: const StockView(),
      );
}

/// Reads [StockViewModel] from above.
class StockView extends BaseStatefulPage {
  const StockView({super.key});

  @override
  State<StockView> createState() => _StockViewState();
}

class _StockViewState extends BaseStatefulState<StockView> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<StockViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  bool get _canEdit => context.read<CompanyViewModel>().state.can(Permission.stock);
  bool _can(Permission p) => context.read<CompanyViewModel>().state.can(p);

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.navStock),
        actions: [
          if (_canEdit)
            PopupMenuButton<_StockAction>(
              onSelected: (a) => switch (a) {
                _StockAction.count => _count(),
                _StockAction.addItem => _editItem(null),
                _StockAction.paySupplier => _paySupplier(),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: _StockAction.count, child: Text(context.l10n.actionStockCount)),
                if (_can(Permission.menu))
                  PopupMenuItem(value: _StockAction.addItem, child: Text(context.l10n.actionAddItem)),
                if (_can(Permission.pay))
                  PopupMenuItem(value: _StockAction.paySupplier, child: Text(context.l10n.actionPaySupplier)),
              ],
            ),
        ],
      );

  @override
  Widget? floatingActionButton() => _canEdit
      ? FloatingActionButton.extended(
          heroTag: 'stock-fab',
          backgroundColor: CustomColors.actionPrimaryDefault,
          onPressed: _buy,
          icon: const Icon(Icons.add_shopping_cart),
          label: Text(context.l10n.actionBuyStock),
        )
      : null;

  Future<void> _buy() async {
    final saved = await BuyStockPage.open(context);
    if (saved == true && mounted) await context.read<StockViewModel>().load();
  }

  Future<void> _count() async {
    final saved = await StockCountPage.open(context);
    if (saved == true && mounted) await context.read<StockViewModel>().load();
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<StockViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<StockViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<StockViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<StockViewModel>();
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp16, AppSizer.sp16, AppSizer.sp96),
            children: [
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(AppSizer.sp16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.stockValue(rmOf(context, state.totalValue)),
                                style: textTheme.titleSmall?.copyWith(fontFamily: FontFamily.robotoMono.family)),
                            SizedBox(height: AppSizer.sp4),
                            Text(
                              l10n.stockLowCount(state.low.length),
                              style: textTheme.labelMedium?.copyWith(
                                color: state.low.isEmpty ? CustomColors.textSuccess : CustomColors.textCritcal,
                              ),
                            ),
                            if (state.owedToSuppliers > 0)
                              Row(children: [
                                Expanded(
                                  child: Text(l10n.stockOwedSuppliers(rmOf(context, state.owedToSuppliers)),
                                      style: textTheme.labelMedium?.copyWith(color: CustomColors.textWarning)),
                                ),
                                if (_can(Permission.pay))
                                  TextButton(onPressed: _paySupplier, child: Text(l10n.actionPaySupplier)),
                              ]),
                          ],
                        ),
                      ),
                    ),
                    Row(children: [
                      const Spacer(),
                      Text(l10n.stockLowOnly, style: textTheme.labelMedium),
                      Switch(
                        value: state.lowOnly,
                        activeThumbColor: CustomColors.actionPrimaryDefault,
                        onChanged: vm.setLowOnly,
                      ),
                    ]),
                    if (state.shown.isEmpty)
                      Padding(
                        padding: EdgeInsets.all(AppSizer.sp24),
                        child: Text(state.lowOnly ? l10n.stockLowCount(0) : l10n.noStockItems,
                            textAlign: TextAlign.center,
                            style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                      )
                    else
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final (i, item) in state.shown.indexed) ...[
                            if (i > 0) const Divider(height: 1),
                            StockItemTile(item: item, onTap: () => _details(item)),
                          ],
                        ]),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (state.isLoading || state.isSaving) buildLoadingIndicator(),
      ],
    );
  }

  /// The item, its history, and what can be done with it.
  void _details(InventoryItemModel item) {
    final vm = context.read<StockViewModel>();
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final history = vm.movements(item);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.8),
          child: FutureBuilder<MyResponse<List<StockMovementModel>, dynamic>>(
            future: history,
            builder: (context, snapshot) {
              final moves = snapshot.data?.data ?? const <StockMovementModel>[];
              final loaded = snapshot.connectionState == ConnectionState.done;
              return ListView(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(AppSizer.sp16, 0, AppSizer.sp16, AppSizer.sp16),
                children: [
                  StockItemTile(item: item),
                  if (_canEdit)
                    Wrap(spacing: AppSizer.sp8, children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _waste(item);
                        },
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: Text(l10n.actionRecordWaste),
                      ),
                      if (loaded && moves.isEmpty)
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            _startingStock(item);
                          },
                          icon: const Icon(Icons.flag_outlined),
                          label: Text(l10n.actionStartingStock),
                        ),
                      if (_can(Permission.menu))
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            _editItem(item);
                          },
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(l10n.actionEdit),
                        ),
                    ]),
                  Padding(
                    padding: EdgeInsets.only(top: AppSizer.sp12, bottom: AppSizer.sp4),
                    child: Text(l10n.stockHistory, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  if (!loaded) const Center(child: CircularProgressIndicator()),
                  for (final m in moves)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.kind.label(context)),
                      subtitle:
                          Text([DateFormat.yMMMd(locale).format(m.date), if (m.reason != null) m.reason!].join(' · ')),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${m.qty > 0 ? '+' : ''}${qtyWithUnit(context, m.qty, item.unit)}',
                            style: textTheme.labelLarge?.copyWith(
                              fontFamily: FontFamily.robotoMono.family,
                              color: m.qty < 0 ? CustomColors.textCritcal : CustomColors.textSuccess,
                            ),
                          ),
                          Text('→ ${Qty.format(m.qtyAfter)}', style: textTheme.labelSmall),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _editItem(InventoryItemModel? existing) async {
    final vm = context.read<StockViewModel>();
    final l10n = context.l10n;
    final accounts = vm.state.inventoryAccounts;
    if (accounts.isEmpty) return;
    var unit = existing?.unit ?? StockUnit.piece;
    var accountId = existing?.accountId ?? vm.state.accountByKey('inventory')?.id ?? accounts.first.id;
    var minLevel = existing?.minLevel ?? 0;
    var isActive = existing?.isActive ?? true;
    String? error;
    final key = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => WithControllers(
        initial: [existing?.name ?? ''],
        builder: (dialogContext, c) => StatefulBuilder(
          builder: (dialogContext, setLocal) => AppAlertDialog(
            title: existing == null ? l10n.addItemTitle : l10n.editItemTitle,
            errorText: error,
            maxWidth: 440,
            content: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CustomTextFormField(
                    l10n.itemNameLabel,
                    isRequired: true,
                    controller: c[0],
                    maxLength: 80,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.required(context),
                  ),
                  LabeledField(
                    l10n.unitLabel,
                    isRequired: true,
                    child: Wrap(spacing: AppSizer.sp8, children: [
                      for (final u in StockUnit.values)
                        AppChoiceChip(
                          label: Text(u.label(context)),
                          selected: u == unit,
                          onSelected: (_) => setLocal(() => unit = u),
                        ),
                    ]),
                  ),
                  QtyField(
                    label: l10n.minLevelLabel,
                    initial: minLevel,
                    unit: unit,
                    onChanged: (q) => minLevel = q ?? 0,
                  ),
                  LabeledField(
                    l10n.categoryAccountLabel,
                    isRequired: true,
                    child: DropdownButtonFormField<String>(
                      initialValue: accounts.any((a) => a.id == accountId) ? accountId : null,
                      isExpanded: true,
                      style: appFieldTextStyle(context),
                      decoration: appInputDecoration(),
                      items: [
                        for (final a in accounts)
                          DropdownMenuItem(value: a.id, child: Text(a.name, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setLocal(() => accountId = v ?? accountId),
                    ),
                  ),
                  if (existing != null)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: isActive,
                      activeThumbColor: CustomColors.actionPrimaryDefault,
                      title: Text(l10n.activeLabel),
                      onChanged: (v) => setLocal(() => isActive = v),
                    ),
                ],
              ),
            ),
            confirmButtonText: l10n.actionSave,
            onConfirmPressed: () async {
              if (!(key.currentState?.validate() ?? false)) return;
              final res = await vm.saveItem(
                existing: existing,
                name: c[0].text,
                unit: unit,
                accountId: accountId,
                minLevel: minLevel,
                isActive: isActive,
              );
              if (!dialogContext.mounted) return;
              if (res.isComplete) {
                Navigator.of(dialogContext).pop();
              } else {
                setLocal(() => error = errorMessageOf(res.error));
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> _waste(InventoryItemModel item) async {
    final l10n = context.l10n;
    final reasons = [l10n.wasteReasonExpired, l10n.wasteReasonSpoiled, l10n.wasteReasonDropped];
    var qty = 0;
    var reason = reasons.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AppAlertDialog(
          title: '${l10n.actionRecordWaste}: ${item.name}',
          confirmButtonText: l10n.actionSave,
          confirmEnabled: qty > 0,
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            QtyField(
                label: l10n.wasteQtyLabel,
                isRequired: true,
                unit: item.unit,
                onChanged: (q) => setLocal(() => qty = q ?? 0)),
            Wrap(spacing: AppSizer.sp8, children: [
              for (final r in reasons)
                AppChoiceChip(label: Text(r), selected: r == reason, onSelected: (_) => setLocal(() => reason = r)),
            ]),
          ]),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final res = await context.read<StockViewModel>().recordWaste(item, qty, reason);
    if (mounted && res.isComplete) showSnackBarMessage(l10n.wasteSaved);
  }

  Future<void> _startingStock(InventoryItemModel item) async {
    final l10n = context.l10n;
    var qty = 0, cost = 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AppAlertDialog(
          title: '${l10n.actionStartingStock}: ${item.name}',
          description: l10n.startingStockHint,
          confirmButtonText: l10n.actionSave,
          confirmEnabled: qty > 0,
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            QtyField(
                label: l10n.qtyLabel,
                isRequired: true,
                unit: item.unit,
                onChanged: (q) => setLocal(() => qty = q ?? 0)),
            MoneyField(label: l10n.unitCostLabel, isRequired: true, onChanged: (c) => setLocal(() => cost = c)),
          ]),
        ),
      ),
    );
    if (ok == true && mounted) await context.read<StockViewModel>().setOpeningStock(item, qty, cost);
  }

  Future<void> _paySupplier() async {
    final l10n = context.l10n;
    final vm = context.read<StockViewModel>();
    final accounts = vm.state.cashAccounts;
    var accountId = accounts.where((a) => a.systemKey == 'bank').firstOrNull?.id ?? accounts.firstOrNull?.id;
    var amount = vm.state.owedToSuppliers;
    final result = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => WithControllers(
        initial: const [''],
        builder: (dialogContext, c) => StatefulBuilder(
          builder: (dialogContext, setLocal) => AppAlertDialog(
            title: l10n.actionPaySupplier,
            description: vm.state.owedToSuppliers > 0
                ? l10n.stockOwedSuppliers(rmOf(context, vm.state.owedToSuppliers))
                : null,
            confirmButtonText: l10n.actionPaySupplier,
            confirmEnabled: amount > 0 && accountId != null,
            onConfirmPressed: () => Navigator.of(dialogContext).pop(c[0].text),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              MoneyField(
                  label: l10n.amountLabel,
                  isRequired: true,
                  initialCents: amount,
                  onChanged: (v) => setLocal(() => amount = v)),
              CustomTextFormField(l10n.supplierLabel,
                  showOptional: true, controller: c[0], hintText: l10n.supplierHint),
              Text(l10n.expensePaidFrom, style: Theme.of(context).textTheme.labelMedium),
              Wrap(spacing: AppSizer.sp8, children: [
                for (final a in accounts)
                  AppChoiceChip(
                      label: Text(a.name),
                      selected: a.id == accountId,
                      onSelected: (_) => setLocal(() => accountId = a.id)),
              ]),
            ]),
          ),
        ),
      ),
    );
    final account = accountId;
    if (result == null || account == null || !mounted) return;
    await vm.paySupplier(amount, account, result);
  }
}
