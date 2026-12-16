import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../config/app_config.dart';
import '../../model/company/company_model.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/shop_repository.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/dashboard/dashboard_view_model.dart';
import '../base_stateful_page.dart';
import '../expense/expense_form_page.dart';
import '../inventory/buy_stock_page.dart';
import '../shop/owner_money_page.dart';
import '../widgets/accounting_entry_panel.dart';
import 'widgets/recent_entry_tile.dart';
import 'widgets/summary_card.dart';

/// Home: money on hand, today's and this month's figures in plain words,
/// quick actions, and recent activity.
class UserDashboardPage extends BaseStatefulPage {
  const UserDashboardPage({super.key});

  @override
  State<UserDashboardPage> createState() => _UserDashboardPageState();
}

class _UserDashboardPageState extends BaseStatefulState<UserDashboardPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = context.read<DashboardViewModel>();
      vm.reset(); // global VM: start each visit fresh
      await vm.load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() {
    final shop = context
        .select<CompanyViewModel, String?>((vm) => vm.state.company?.name);
    return AppBar(title: Text(shop ?? context.l10n.navHome));
  }

  @override
  Widget body() {
    _urgentErrorObservable =
        context.select<DashboardViewModel, ErrorModel>((vm) => vm.urgentError);
    final response =
        context.select<DashboardViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = context.read<DashboardViewModel>();
      if (response.status == ResponseStatus.COMPLETE) {
        vm.consumed();
      } else if (response.status == ResponseStatus.ERROR) {
        showErrorAlertDialog<void>(response: response);
        vm.consumed(); // prevents re-showing on the next rebuild
      }
    });

    final isLoading =
        context.select<DashboardViewModel, bool>((vm) => vm.state.isLoading);

    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final size = WindowSize.fromWidth(constraints.maxWidth);
            return size.isExpanded
                ? _twoPaneLayout()
                : _singleColumnLayout(size, constraints.maxWidth);
          },
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Future<void> _refresh() => context.read<DashboardViewModel>().load();

  Future<void> _ownerMoney(OwnerMoneyKind kind) async {
    final saved = await OwnerMoneyPage.open(context, kind);
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _buyStock() async {
    final saved = await BuyStockPage.open(context);
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _recordExpense() async {
    final saved = await ExpenseFormPage.open(context);
    if (saved == true && mounted) await _refresh();
  }

  /// Phones and portrait tablets: one scrolling column.
  Widget _singleColumnLayout(WindowSize size, double width) {
    final gutter = AppSizer.sp16;
    final sidePadding = width > Responsive.maxContentWidth + gutter * 2
        ? (width - Responsive.maxContentWidth) / 2
        : gutter;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(sidePadding, gutter, sidePadding, 0),
            sliver: SliverToBoxAdapter(child: _summary(size)),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
                sidePadding, AppSizer.sp24, sidePadding, AppSizer.sp8),
            sliver: SliverToBoxAdapter(
                child: _sectionTitle(context.l10n.recentEntriesTitle)),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(sidePadding, 0, sidePadding, gutter),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: CustomColors.surfaceDefault,
                borderRadius: BorderRadius.circular(AppSizer.sp12),
                border: Border.all(color: CustomColors.borderDefaultSub),
              ),
              sliver: SliverPadding(
                padding: EdgeInsets.symmetric(vertical: AppSizer.sp4),
                sliver: _recentList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Landscape tablets: figures on the left, recent activity on the right.
  Widget _twoPaneLayout() {
    final gutter = AppSizer.sp24;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: EdgeInsets.all(gutter),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: AppSizer.sp320 + AppSizer.sp40,
                child:
                    SingleChildScrollView(child: _summary(WindowSize.expanded)),
              ),
              SizedBox(width: gutter),
              Expanded(
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(AppSizer.sp16,
                              AppSizer.sp16, AppSizer.sp16, AppSizer.sp8),
                          sliver: SliverToBoxAdapter(
                              child: _sectionTitle(
                                  context.l10n.recentEntriesTitle)),
                        ),
                        _recentList(),
                        SliverToBoxAdapter(
                            child: SizedBox(height: AppSizer.sp8)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: EdgeInsets.only(bottom: AppSizer.sp8, left: AppSizer.sp4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
      );

  /// Money now, today, this month, quick actions.
  Widget _summary(WindowSize size) => Consumer<DashboardViewModel>(
        builder: (context, vm, _) {
          final l10n = context.l10n;
          final state = vm.state;
          final locale = Localizations.localeOf(context).toLanguageTag();
          final role =
              context.select<CompanyViewModel, MemberRole>((c) => c.state.role);
          final spacing = AppSizer.sp12;
          String rm(int cents) => 'RM ${Money.format(cents, locale)}';
          final theme = Theme.of(context);

          final cash = SummaryCard(
            label: l10n.homeCashTitle,
            amount: state.cashTotal,
            icon: Icons.account_balance_wallet_outlined,
            highlighted: true,
            footnote: state.cashAccounts.isEmpty
                ? null
                : [
                    for (final a in state.cashAccounts)
                      '${a.name}: ${rm(a.balance)}'
                  ].join('\n'),
          );
          final today = SummaryCard(
            label: l10n.homeSalesToday,
            amount: state.salesToday,
            icon: Icons.point_of_sale,
            accentColor: CustomColors.iconSuccess,
            accentSurface: CustomColors.surfaceSuccessSubdued,
            footnote: l10n.homeYesterday(rm(state.salesYesterday)),
          );
          final month = _monthCard(state, rm);

          // One shape for every quick action; primary colour throughout.
          final actionShape = RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizer.sp8),
          );
          final actionPadding = EdgeInsets.symmetric(
            horizontal: AppSizer.sp16,
            vertical: AppSizer.sp12,
          );
          final filledStyle = FilledButton.styleFrom(
            backgroundColor: CustomColors.primaryColor,
            foregroundColor: Colors.white,
            shape: actionShape,
            padding: actionPadding,
          );
          final outlinedStyle = OutlinedButton.styleFrom(
            foregroundColor: CustomColors.primaryColor,
            side: const BorderSide(color: CustomColors.primaryColor),
            shape: actionShape,
            padding: actionPadding,
          );

          final buttons = [
            if (role.can(Permission.expenses))
              FilledButton.icon(
                style: filledStyle,
                onPressed: _recordExpense,
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text(l10n.actionRecordExpense),
              ),
            if (AppConfig.stockEnabled && role.can(Permission.stock))
              OutlinedButton.icon(
                style: outlinedStyle,
                onPressed: _buyStock,
                icon: const Icon(Icons.add_shopping_cart),
                label: Text(l10n.actionBuyStock),
              ),
            if (role.can(Permission.books)) ...[
              OutlinedButton.icon(
                style: outlinedStyle,
                onPressed: () => _ownerMoney(OwnerMoneyKind.capitalIn),
                icon: const Icon(Icons.south_west),
                label: Text(l10n.actionOwnerIn),
              ),
              OutlinedButton.icon(
                style: outlinedStyle,
                onPressed: () => _ownerMoney(OwnerMoneyKind.drawing),
                icon: const Icon(Icons.north_east),
                label: Text(l10n.actionOwnerOut),
              ),
            ],
          ];
          final actions = buttons.isEmpty
              ? null
              : Wrap(
                  spacing: AppSizer.sp8,
                  runSpacing: AppSizer.sp8,
                  children: buttons);

          final figures = switch (size) {
            WindowSize.medium => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cash),
                  SizedBox(width: spacing),
                  Expanded(
                      child: Column(
                          children: [today, SizedBox(height: spacing), month])),
                ],
              ),
            _ => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cash,
                  SizedBox(height: spacing),
                  today,
                  SizedBox(height: spacing),
                  month
                ],
              ),
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (AppConfig.stockEnabled && state.lowStock.isNotEmpty) ...[
                Card(
                  color: CustomColors.surfaceCriticalSubdued,
                  child: ListTile(
                    titleAlignment: ListTileTitleAlignment.center,
                    leading: const Icon(Icons.warning_amber_rounded,
                        color: CustomColors.textCritcal),
                    title: Text(
                      l10n.stockLowCount(
                        state.lowStock.length,
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: AppSizer.sp18,
                        color: CustomColors.textDefault,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      state.lowStock.map((i) => i.name).join(', '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: AppSizer.sp14,
                        color: CustomColors.textDefault,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: spacing),
              ],
              figures,
              if (actions != null) ...[
                SizedBox(height: AppSizer.sp20),
                _sectionTitle(l10n.homeQuickActions),
                actions,
              ],
            ],
          );
        },
      );

  Widget _monthCard(DashboardState state, String Function(int) rm) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final m = state.month;
    final profit = m?.profit ?? 0;
    Widget line(String label, int cents, {bool bold = false, Color? color}) =>
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: textTheme.labelMedium
                        ?.copyWith(fontWeight: bold ? FontWeight.w700 : null))),
            Text(rm(cents),
                style: textTheme.labelLarge?.copyWith(
                  fontFamily: FontFamily.robotoMono.family,
                  fontWeight: bold ? FontWeight.w700 : null,
                  color: color,
                )),
          ]),
        );
    return Card(
      child: Padding(
        padding: EdgeInsets.all(AppSizer.sp16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.homeThisMonth,
                style: textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w500)),
            SizedBox(height: AppSizer.sp8),
            line(l10n.homeMonthSales,
                (m?.netSales ?? 0) + (m?.otherIncome ?? 0)),
            line(l10n.homeMonthCosts,
                (m?.costOfSales ?? 0) + (m?.expenses ?? 0)),
            const Divider(),
            line(
              profit >= 0 ? l10n.homeMonthProfit : l10n.homeMonthLoss,
              profit.abs(),
              bold: true,
              color: profit >= 0
                  ? CustomColors.textSuccess
                  : CustomColors.textCritcal,
            ),
            SizedBox(height: AppSizer.sp4),
            Text(l10n.homeProfitNote,
                style: textTheme.labelSmall
                    ?.copyWith(color: CustomColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _recentList() => Selector<DashboardViewModel, List<JournalEntryModel>>(
        selector: (_, vm) => vm.state.recentEntries,
        builder: (context, entries, _) {
          if (entries.isEmpty) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(AppSizer.sp24),
                child: Text(
                  context.l10n.noPostedEntries,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: CustomColors.textSecondary),
                ),
              ),
            );
          }
          return SliverList.separated(
            itemCount: entries.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => RecentEntryTile(
                entry: entries[i], onTap: () => _showEntry(entries[i])),
          );
        },
      );

  /// What an activity recorded, with its accounting entry opened.
  void _showEntry(JournalEntryModel entry) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                AppSizer.sp16, 0, AppSizer.sp16, AppSizer.sp16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RecentEntryTile(entry: entry),
                AccountingEntryPanel(
                  initiallyExpanded: true,
                  lines: [
                    for (final l in entry.lines)
                      (
                        account: l.accountName,
                        debit: l.debit,
                        credit: l.credit
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}
