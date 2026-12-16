import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/expense/expense_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/expense/expense_categories_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/with_controllers.dart';
import 'widgets/expense_labels.dart';
import '../widgets/alert_dialog.dart';

/// The shop's expense categories and the account each is recorded in.
class ExpenseCategoriesPage extends BaseStatefulPage {
  const ExpenseCategoriesPage({super.key});

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => ExpenseCategoriesViewModel(companyId: companyId),
        child: const ExpenseCategoriesPage(),
      ),
    ));
  }

  @override
  State<ExpenseCategoriesPage> createState() => _ExpenseCategoriesPageState();
}

class _ExpenseCategoriesPageState extends BaseStatefulState<ExpenseCategoriesPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ExpenseCategoriesViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.expenseCategoriesTitle));

  bool get _canEdit => context.read<CompanyViewModel>().state.can(Permission.menu);

  @override
  Widget? floatingActionButton() => _canEdit
      ? FloatingActionButton.extended(
          heroTag: 'categories-fab',
          backgroundColor: CustomColors.actionPrimaryDefault,
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add),
          label: Text(context.l10n.actionAddCategory),
        )
      : null;

  Future<void> _edit(ExpenseCategoryModel? existing) async {
    final vm = context.read<ExpenseCategoriesViewModel>();
    final l10n = context.l10n;
    final accounts = vm.state.accounts;
    if (accounts.isEmpty) return;
    final nameText = existing == null ? '' : existing.label(context);
    var icon = existing?.icon ?? 'receipt';
    var accountId = existing?.accountId ?? accounts.last.id;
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
            title: existing == null ? l10n.addCategoryTitle : l10n.editCategoryTitle,
            errorText: error,
            maxWidth: 460,
            content: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CustomTextFormField(
                    l10n.categoryNameLabel,
                    isRequired: true,
                    controller: controllers[0],
                    maxLength: 60,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.required(context),
                  ),
                  Wrap(
                    spacing: AppSizer.sp4,
                    children: [
                      for (final MapEntry(key: k, value: data) in expenseIcons.entries)
                        IconButton(
                          isSelected: k == icon,
                          icon: Icon(data),
                          color: k == icon ? CustomColors.actionPrimaryDefault : CustomColors.iconDefault,
                          onPressed: () => setLocal(() => icon = k),
                        ),
                    ],
                  ),
                  SizedBox(height: AppSizer.sp12),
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
                          DropdownMenuItem(
                              value: a.id, child: Text('${a.code}  ${a.name}', overflow: TextOverflow.ellipsis)),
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
              // A built-in category keeps its stored name unless renamed.
              final typed = controllers[0].text.trim();
              final keepName = existing?.key != null && typed == existing!.label(context);
              final res = await vm.save(
                existing: existing,
                name: keepName ? existing.name : typed,
                icon: icon,
                accountId: accountId,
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

  @override
  Widget body() {
    _urgentErrorObservable = context.select<ExpenseCategoriesViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<ExpenseCategoriesViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<ExpenseCategoriesViewModel>().consumed();
    });

    final l10n = context.l10n;
    final state = context.watch<ExpenseCategoriesViewModel>().state;
    final textTheme = Theme.of(context).textTheme;
    final canEdit = _canEdit;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp16, AppSizer.sp16, AppSizer.sp96),
          children: [
            ResponsiveCenter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: AppSizer.sp12),
                    child: Text(l10n.expenseCategoriesSubtitle,
                        style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                  ),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (final (i, c) in state.categories.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          onTap: canEdit ? () => _edit(c) : null,
                          leading: Icon(c.iconData,
                              color: c.isActive ? CustomColors.iconPrimary : CustomColors.textDisabled),
                          title: Text(c.label(context),
                              style: textTheme.labelLarge?.copyWith(
                                color: c.isActive ? null : CustomColors.textDisabled,
                              )),
                          subtitle: Text(
                            [
                              if (state.accountOf(c.accountId) case final a?) '${a.code} ${a.name}',
                              if (!c.isActive) l10n.inactiveLabel,
                            ].join(' · '),
                            style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                          ),
                          trailing: canEdit ? const Icon(Icons.edit_outlined) : null,
                        ),
                      ],
                    ]),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (state.isLoading || state.isSaving) buildLoadingIndicator(),
      ],
    );
  }
}
