import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/inventory/inventory_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/sales/sales_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/inventory/recipe_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/form_fields.dart';
import 'widgets/inventory_widgets.dart';
import '../widgets/app_menu.dart';

/// A product's ingredients per one sold, with its cost and profit at
/// today's average prices.
class RecipePage extends BaseStatefulPage {
  const RecipePage({super.key});

  static Future<void> open(BuildContext context, ProductModel product) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => RecipeViewModel(companyId: companyId, product: product),
        child: const RecipePage(),
      ),
    ));
  }

  @override
  State<RecipePage> createState() => _RecipePageState();
}

class _RecipePageState extends BaseStatefulState<RecipePage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RecipeViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.recipeTitle(context.read<RecipeViewModel>().product.name)));

  Future<void> _save() async {
    final vm = context.read<RecipeViewModel>();
    final res = await vm.save();
    if (!mounted || !res.isComplete) return;
    vm.consumed();
    showSnackBarMessage(context.l10n.recipeSaved);
    Navigator.of(context).pop();
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<RecipeViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<RecipeViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<RecipeViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<RecipeViewModel>();
    final textTheme = Theme.of(context).textTheme;
    final canEdit = context.read<CompanyViewModel>().state.can(Permission.menu);

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.all(AppSizer.sp16),
          children: [
            ResponsiveCenter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.recipeHint, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                SizedBox(height: AppSizer.sp12),
                for (final line in vm.lines)
                  if (vm.itemOf(line.itemId) case final item?)
                    Card(
                      key: ValueKey(line.itemId),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(AppSizer.sp12, AppSizer.sp8, AppSizer.sp4, AppSizer.sp8),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(item.name, style: textTheme.labelLarge),
                              Text(rmOf(context, vm.costOf(line)),
                                  style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary)),
                            ]),
                          ),
                          SizedBox(
                            width: AppSizer.sp130,
                            child: QtyField(
                              label: '',
                              initial: line.qty,
                              unit: item.unit,
                              onChanged: (q) => vm.setQty(line.itemId, q ?? 0),
                              marginBottom: 0,
                            ),
                          ),
                          if (canEdit) IconButton(icon: const Icon(Icons.close), onPressed: () => vm.remove(line.itemId)),
                        ]),
                      ),
                    ),
                if (canEdit && vm.notAdded.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AppMenu<InventoryItemModel>(
                      alignEnd: false,
                      onSelected: vm.add,
                      items: [for (final i in vm.notAdded) AppMenuItem(i, i.name)],
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSizer.sp12),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.add, color: CustomColors.actionPrimaryDefault),
                          SizedBox(width: AppSizer.sp4),
                          Text(l10n.actionAddItem, style: textTheme.labelLarge?.copyWith(color: CustomColors.actionPrimaryDefault)),
                        ]),
                      ),
                    ),
                  ),
                Card(
                  color: CustomColors.surfacePrimarySubdued,
                  child: Padding(
                    padding: EdgeInsets.all(AppSizer.sp16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l10n.recipeCost(rmOf(context, vm.cost)), style: textTheme.labelLarge),
                      Text(
                        l10n.recipeMargin(rmOf(context, vm.margin), vm.marginPercent),
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: vm.margin >= 0 ? CustomColors.textSuccess : CustomColors.textCritcal,
                        ),
                      ),
                    ]),
                  ),
                ),
                SizedBox(height: AppSizer.sp16),
                if (canEdit) PrimaryButton(label: l10n.actionSave, isBusy: vm.isSaving, onPressed: vm.isSaving ? null : _save),
              ]),
            ),
          ],
        ),
        if (vm.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
