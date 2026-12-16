import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/accounts/chart_of_accounts_view_model.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import 'widgets/account_form_dialog.dart';
import 'widgets/account_labels.dart';
import 'widgets/account_tile.dart';
import '../widgets/alert_dialog.dart';
import '../widgets/app_toggles.dart';

class ChartOfAccountsPage extends BaseStatefulPage {
  const ChartOfAccountsPage({super.key});

  @override
  State<ChartOfAccountsPage> createState() => _ChartOfAccountsPageState();
}

class _ChartOfAccountsPageState extends BaseStatefulState<ChartOfAccountsPage> {
  ErrorModel? _urgentErrorObservable;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = context.read<ChartOfAccountsViewModel>();
      vm.reset(); // global VM: start each visit fresh
      await vm.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.chartOfAccountsTitle));

  @override
  Widget? floatingActionButton() {
    final canEdit = context.select<CompanyViewModel, bool>((vm) => vm.state.canEditBooks);
    if (!canEdit) return null;
    return FloatingActionButton.extended(
      // Home tabs stay alive together; each FAB needs its own hero tag.
      heroTag: 'accounts-fab',
      backgroundColor: CustomColors.actionPrimaryDefault,
      onPressed: () => _openForm(),
      icon: const Icon(Icons.add),
      label: Text(context.l10n.actionAddAccount),
    );
  }

  Future<void> _openForm([AccountModel? account]) async {
    final saved = await AccountFormDialog.show(context, account: account);
    if (!mounted || saved != true) return;
    showSnackBarMessage(context.l10n.accountSaved);
  }

  Future<void> _onAction(AccountModel account, AccountAction action) async {
    final vm = context.read<ChartOfAccountsViewModel>();
    switch (action) {
      case AccountAction.edit:
        await _openForm(account);
      case AccountAction.toggleActive:
        await vm.setActive(account, !account.isActive);
      case AccountAction.delete:
        if (!await _confirmDelete(account) || !mounted) return;
        final deleted = await vm.delete(account);
        if (!mounted || !deleted) return;
        showSnackBarMessage(context.l10n.accountDeleted);
    }
  }

  Future<bool> _confirmDelete(AccountModel account) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        title: l10n.deleteAccountTitle,
        description: l10n.deleteAccountMessage(account.code, account.name),
        confirmButtonText: l10n.actionDelete,
        confirmButtonTheme: ExpandedButtonTheme.error,
      ),
    );
    return ok ?? false;
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<ChartOfAccountsViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<ChartOfAccountsViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = context.read<ChartOfAccountsViewModel>();
      if (response.status == ResponseStatus.ERROR) {
        showErrorAlertDialog<void>(response: response);
        vm.consumed();
      } else if (response.status == ResponseStatus.COMPLETE) {
        vm.consumed();
      }
    });

    final isLoading = context.select<ChartOfAccountsViewModel, bool>((vm) => vm.state.isLoading);
    final canEdit = context.select<CompanyViewModel, bool>((vm) => vm.state.canEditBooks);

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () => context.read<ChartOfAccountsViewModel>().load(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: ResponsiveCenter(child: _toolbar(canEdit))),
              _groups(canEdit),
              // Room for the FAB over the last row.
              SliverToBoxAdapter(child: SizedBox(height: AppSizer.sp96)),
            ],
          ),
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Widget _toolbar(bool canEdit) {
    final l10n = context.l10n;
    final showInactive = context.select<ChartOfAccountsViewModel, bool>((vm) => vm.state.showInactive);
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp16, AppSizer.sp16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canEdit)
            Padding(
              padding: EdgeInsets.only(bottom: AppSizer.sp12),
              child: Text(
                l10n.viewOnlyNotice,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
              ),
            ),
          CustomTextFormField(
            '',
            controller: _search,
            hintText: l10n.searchAccountsHint,
            prefixIcon: const Icon(Icons.search),
            textInputAction: TextInputAction.search,
            autoCorrect: false,
            marginBottom: 0,
            onChanged: context.read<ChartOfAccountsViewModel>().setQuery,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.showInactiveLabel, style: Theme.of(context).textTheme.labelMedium),
                SizedBox(width: AppSizer.sp8),
                AppSwitch(
                  value: showInactive,
                  onChanged: context.read<ChartOfAccountsViewModel>().setShowInactive,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One header + card per account type. Rebuilds only when the filtered
  /// groups change, not on every saving/loading flag.
  Widget _groups(bool canEdit) => Selector<ChartOfAccountsViewModel, ChartOfAccountsState>(
        selector: (_, vm) => vm.state,
        shouldRebuild: (prev, next) =>
            !identical(prev.accounts, next.accounts) ||
            prev.query != next.query ||
            prev.showInactive != next.showInactive ||
            prev.hasLoaded != next.hasLoaded,
        builder: (context, state, _) {
          final groups = state.groups;
          if (groups.isEmpty) {
            return SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  state.hasLoaded ? context.l10n.noAccountsFound : '',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                ),
              ),
            );
          }
          return SliverList.list(
            children: [
              for (final MapEntry(key: subtype, value: accounts) in groups.entries)
                ResponsiveCenter(child: _group(subtype, accounts, canEdit)),
            ],
          );
        },
      );

  /// Plain-language heading with the formal statement name under it.
  Widget _group(AccountSubtype subtype, List<AccountModel> accounts, bool canEdit) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp8, AppSizer.sp16, AppSizer.sp8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: AppSizer.sp8, left: AppSizer.sp4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subtype.section(context), style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        '${subtype.type.label(context)} · ${subtype.label(context)}',
                        style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text(
                  context.l10n.accountCount(accounts.length),
                  style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                ),
              ],
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < accounts.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  AccountTile(
                    key: ValueKey(accounts[i].id),
                    account: accounts[i],
                    onAction: canEdit ? (action) => _onAction(accounts[i], action) : null,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
