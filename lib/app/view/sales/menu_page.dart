import 'package:flutter/material.dart';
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
import '../../viewmodel/sales/products_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/with_controllers.dart';
import '../widgets/money_field.dart';
import '../inventory/recipe_page.dart';
import 'widgets/sales_labels.dart';
import '../widgets/alert_dialog.dart';

/// The menu: products by category with their prices. Switching a product off
/// hides it from Sell but keeps its sales history.
class MenuPage extends BaseStatefulPage {
  const MenuPage({super.key});

  /// Ticks each time the menu page closes. The Sell tab stays alive in the
  /// home shell's IndexedStack, so it listens to this to pick up products
  /// or categories that were added, renamed or set inactive, whichever tab
  /// opened the menu.
  static final closed = ValueNotifier<int>(0);

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => ProductsViewModel(companyId: companyId),
        child: const MenuPage(),
      ),
    ));
    closed.value++;
  }

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends BaseStatefulState<MenuPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ProductsViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.menuTitle),
        actions: [
          if (_canEdit)
            IconButton(
              tooltip: context.l10n.actionAddCategory,
              icon: const Icon(Icons.create_new_folder_outlined),
              onPressed: () => _editCategory(null),
            ),
        ],
      );

  bool get _canEdit =>
      context.read<CompanyViewModel>().state.can(Permission.menu);

  @override
  Widget? floatingActionButton() => _canEdit
      ? FloatingActionButton.extended(
          heroTag: 'menu-fab',
          backgroundColor: CustomColors.actionPrimaryDefault,
          onPressed: () => _editProduct(null),
          icon: const Icon(Icons.add),
          label: Text(context.l10n.actionAddProduct),
        )
      : null;

  Future<void> _editProduct(ProductModel? existing,
      {String? categoryId}) async {
    final vm = context.read<ProductsViewModel>();
    final l10n = context.l10n;
    final categories = vm.state.categories;
    if (categories.isEmpty) return;
    final nameText = existing?.name ?? '';
    var category = existing?.categoryId ?? categoryId ?? categories.first.id;
    var price = existing?.price ?? 0;
    var isActive = existing?.isActive ?? true;
    String? error;
    final key = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => WithControllers(
        initial: [nameText],
        builder: (dialogContext, controllers) => StatefulBuilder(
          builder: (dialogContext, setLocal) => AppAlertDialog(
            title: existing == null
                ? l10n.addProductTitle
                : l10n.editProductTitle,
            errorText: error,
            maxWidth: 440,
            content: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CustomTextFormField(
                    l10n.productNameLabel,
                    isRequired: true,
                    controller: controllers[0],
                    maxLength: 80,
                    textCapitalization: TextCapitalization.words,
                    validator: Validators.required(context),
                  ),
                  MoneyField(
                    label: l10n.priceLabel,
                    isRequired: true,
                    initialCents: price,
                    onChanged: (c) => price = c,
                  ),
                  LabeledField(
                    l10n.categoryLabel,
                    isRequired: true,
                    child: DropdownButtonFormField<String>(
                      initialValue: category,
                      isExpanded: true,
                      style: appFieldTextStyle(context),
                      decoration: appInputDecoration(),
                      items: [
                        for (final c in categories)
                          DropdownMenuItem(
                              value: c.id, child: Text(c.label(context))),
                      ],
                      onChanged: (v) =>
                          setLocal(() => category = v ?? category),
                    ),
                  ),
                  if (existing != null)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: isActive,
                      activeThumbColor: CustomColors.actionPrimaryDefault,
                      title: Text(
                        l10n.activeLabel,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(
                              fontSize: AppSizer.sp16,
                              fontWeight: FontWeight.w700,
                              color: CustomColors.textDefault,
                            ),
                      ),
                      onChanged: (v) => setLocal(() => isActive = v),
                    ),
                ],
              ),
            ),
            confirmButtonText: l10n.actionSave,
            onConfirmPressed: () async {
              if (!(key.currentState?.validate() ?? false)) return;
              final res = await vm.saveProduct(
                existing: existing,
                categoryId: category,
                name: controllers[0].text,
                price: price,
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

  Future<void> _editCategory(ProductCategoryModel? existing) async {
    final vm = context.read<ProductsViewModel>();
    final l10n = context.l10n;
    final nameText = existing == null ? '' : existing.label(context);
    String? error;
    final key = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => WithControllers(
        initial: [nameText],
        builder: (dialogContext, controllers) => StatefulBuilder(
          builder: (dialogContext, setLocal) => AppAlertDialog(
            title: l10n.addMenuCategoryTitle,
            errorText: error,
            content: Form(
              key: key,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CustomTextFormField(
                  l10n.categoryNameLabel,
                  isRequired: true,
                  controller: controllers[0],
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  validator: Validators.required(context),
                  marginBottom: 0,
                ),
              ]),
            ),
            confirmButtonText: l10n.actionSave,
            onConfirmPressed: () async {
              if (!(key.currentState?.validate() ?? false)) return;
              final res = await vm.saveCategory(
                  existing: existing, name: controllers[0].text);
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

  @override
  Widget body() {
    _urgentErrorObservable =
        context.select<ProductsViewModel, ErrorModel>((vm) => vm.urgentError);
    final response =
        context.select<ProductsViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<ProductsViewModel>().consumed();
    });

    final state = context.watch<ProductsViewModel>().state;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final canEdit = _canEdit;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(
              AppSizer.sp16, AppSizer.sp8, AppSizer.sp16, AppSizer.sp96),
          children: [
            for (final c in state.categories)
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                          top: AppSizer.sp12, left: AppSizer.sp4),
                      child: Row(children: [
                        Expanded(
                          child: Text(c.label(context),
                              style: textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        if (canEdit)
                          IconButton(
                            tooltip: context.l10n.actionAddProduct,
                            icon: const Icon(Icons.add),
                            onPressed: () =>
                                _editProduct(null, categoryId: c.id),
                          ),
                      ]),
                    ),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        for (final (i, p)
                            in state.productsIn(c.id).indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            onTap: canEdit ? () => _editProduct(p) : null,
                            title: Text(p.name,
                                style: textTheme.labelLarge?.copyWith(
                                    color: p.isActive
                                        ? null
                                        : CustomColors.textDisabled)),
                            subtitle: p.isActive
                                ? null
                                : Text(context.l10n.inactiveLabel),
                            trailing:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              Text('RM ${Money.format(p.price, locale)}',
                                  style: textTheme.labelLarge?.copyWith(
                                      fontFamily:
                                          FontFamily.robotoMono.family)),
                              IconButton(
                                tooltip: context.l10n.actionIngredients,
                                icon: const Icon(Icons.blender_outlined),
                                onPressed: () => RecipePage.open(context, p),
                              ),
                            ]),
                          ),
                        ],
                      ]),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (state.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
