import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/inventory/inventory_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/inventory/buy_stock_view_model.dart';
import '../base_stateful_page.dart';
import '../reports/widgets/report_widgets.dart';
import '../widgets/accounting_entry_panel.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import 'widgets/inventory_widgets.dart';
import '../widgets/app_choice_chip.dart';

/// Buy stock: pick items, enter how much and what each cost, paid now or
/// owed to the supplier. Pops `true` once saved.
class BuyStockPage extends BaseStatefulPage {
  const BuyStockPage({super.key});

  static Future<bool?> open(BuildContext context) {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return Future.value(false);
    return Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => BuyStockViewModel(companyId: companyId),
        child: const BuyStockPage(),
      ),
    ));
  }

  @override
  State<BuyStockPage> createState() => _BuyStockPageState();
}

class _BuyStockPageState extends BaseStatefulState<BuyStockPage> {
  final _formKey = GlobalKey<FormState>();
  final _supplier = TextEditingController();
  final _note = TextEditingController();
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BuyStockViewModel>().start();
    });
  }

  @override
  void dispose() {
    _supplier.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.actionBuyStock));

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final vm = context.read<BuyStockViewModel>();
    final res = await vm.save(supplier: _supplier.text, note: _note.text);
    if (!mounted || !res.isComplete) return;
    vm.consumed();
    showSnackBarMessage(context.l10n.stockBoughtSaved);
    Navigator.of(context).pop(true);
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<BuyStockViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<BuyStockViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<BuyStockViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<BuyStockViewModel>();
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;
    final busy = state.isSaving;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.all(AppSizer.sp16),
          children: [
            ResponsiveCenter(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, line) in state.lines.indexed)
                      Card(
                        key: ValueKey(line.item.id),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(AppSizer.sp12, AppSizer.sp8, AppSizer.sp4, AppSizer.sp8),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              Expanded(child: Text(line.item.name, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700))),
                              IconButton(icon: const Icon(Icons.close), onPressed: busy ? null : () => vm.removeLine(i)),
                            ]),
                            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Expanded(
                                child: QtyField(
                                  label: l10n.qtyLabel,
                                  isRequired: true,
                                  unit: line.item.unit,
                                  onChanged: (q) => vm.setQty(i, q ?? 0),
                                  marginBottom: 0,
                                ),
                              ),
                              SizedBox(width: AppSizer.sp8),
                              Expanded(
                                child: MoneyField(
                                  label: l10n.lineTotalCost,
                                  isRequired: true,
                                  onChanged: (c) => vm.setCost(i, c),
                                  marginBottom: 0,
                                ),
                              ),
                              SizedBox(width: AppSizer.sp8),
                            ]),
                            if (line.qty > 0 && line.totalCost > 0)
                              Padding(
                                padding: EdgeInsets.only(top: AppSizer.sp4),
                                child: Text(
                                  l10n.perUnit(rmOf(context, (line.totalCost * 1000 / line.qty).round())),
                                  style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                                ),
                              ),
                          ]),
                        ),
                      ),
                    if (state.notAdded.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PopupMenuButton<InventoryItemModel>(
                          enabled: !busy,
                          onSelected: vm.addItem,
                          itemBuilder: (_) => [
                            for (final item in state.notAdded) PopupMenuItem(value: item, child: Text(item.name)),
                          ],
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: AppSizer.sp12),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.add, color: CustomColors.actionPrimaryDefault),
                              SizedBox(width: AppSizer.sp4),
                              Text(l10n.actionAddItem,
                                  style: textTheme.labelLarge?.copyWith(color: CustomColors.actionPrimaryDefault)),
                            ]),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSizer.sp8),
                      child: Row(children: [
                        Expanded(child: Text(l10n.totalLabel, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700))),
                        Text(rmOf(context, state.total),
                            style: textTheme.labelLarge?.copyWith(
                              fontFamily: FontFamily.robotoMono.family,
                              fontWeight: FontWeight.w700,
                            )),
                      ]),
                    ),
                    LabeledField(
                      l10n.expensePaidFrom,
                      isRequired: true,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Wrap(spacing: AppSizer.sp8, runSpacing: AppSizer.sp8, children: [
                          for (final a in state.cashAccounts)
                            AppChoiceChip(
                              label: Text(a.name),
                              selected: !state.onCredit && a.id == state.paidFromId,
                              onSelected: busy ? null : (_) => vm.setPaidFrom(a.id),
                            ),
                          AppChoiceChip(
                            avatar: Icon(Icons.schedule, size: AppSizer.sp18),
                            label: Text(l10n.owedToSupplier),
                            selected: state.onCredit,
                            onSelected: busy ? null : (_) => vm.setOnCredit(),
                          ),
                        ]),
                        if (state.onCredit)
                          Padding(
                            padding: EdgeInsets.only(top: AppSizer.sp8),
                            child: Text(l10n.owedHint, style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary)),
                          ),
                      ]),
                    ),
                    DateField(label: l10n.entryDateLabel, value: state.date, onChanged: vm.setDate),
                    SizedBox(height: AppSizer.sp16),
                    CustomTextFormField(
                      l10n.supplierLabel,
                      showOptional: true,
                      controller: _supplier,
                      hintText: l10n.supplierHint,
                      maxLength: 100,
                      textCapitalization: TextCapitalization.words,
                    ),
                    CustomTextFormField(
                      l10n.noteLabel,
                      showOptional: true,
                      controller: _note,
                      maxLength: 300,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    AccountingEntryPanel(lines: [
                      for (final l in state.preview) (account: l.accountName, debit: l.debit, credit: l.credit),
                    ]),
                    SizedBox(height: AppSizer.sp16),
                    PrimaryButton(label: l10n.actionSave, isBusy: busy, onPressed: state.canSave ? _save : null),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (state.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
