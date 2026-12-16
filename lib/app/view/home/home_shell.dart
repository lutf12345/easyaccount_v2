import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../config/app_config.dart';
import '../../model/company/company_model.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../dashboard/user_dashboard_page.dart';
import '../expense/spend_page.dart';
import '../inventory/stock_page.dart';
import '../sales/sell_page.dart';
import 'more_page.dart';

/// Signed-in shell: bottom navigation on phones, a side rail on wider screens.
/// Home, Sell, Spend, Stock, More (see docs/burgerboss_plan.md). Reports and
/// the accountant's books sit under More.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

/// A tab of the shell.
enum _Tab { home, sell, spend, stock, more }

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Tabs opened so far. A tab is built on its first visit (so it doesn't
  /// load data nobody looked at), then kept alive.
  final Set<_Tab> _visited = {};

  /// The tabs a role sees: a cashier sells, inventory staff look after
  /// stock, everyone gets More.
  static List<_Tab> _tabsFor(MemberRole role) => [
        for (final t in _roleTabs(role))
          if (t != _Tab.stock || AppConfig.stockEnabled) t,
      ];

  static List<_Tab> _roleTabs(MemberRole role) => switch (role) {
        MemberRole.cashier => const [_Tab.sell, _Tab.more],
        MemberRole.inventoryStaff => const [_Tab.stock, _Tab.more],
        MemberRole.viewer || MemberRole.unknown => const [_Tab.home, _Tab.spend, _Tab.stock, _Tab.more],
        _ => const [_Tab.home, _Tab.sell, _Tab.spend, _Tab.stock, _Tab.more],
      };

  static Widget _page(_Tab t) => switch (t) {
        _Tab.home => const UserDashboardPage(),
        _Tab.sell => const SellPage(),
        _Tab.spend => const SpendPage(),
        _Tab.stock => const StockPage(),
        _Tab.more => const MorePage(),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final role = context.select<CompanyViewModel, MemberRole>((vm) => vm.state.role);
    final tabs = _tabsFor(role);
    final index = _index.clamp(0, tabs.length - 1);
    _visited.add(tabs[index]);
    void select(int i) => setState(() {
          _index = i;
          _visited.add(tabs[i]);
        });
    final destinations = [
      for (final t in tabs)
        switch (t) {
          _Tab.home => (Icons.home_outlined, Icons.home, l10n.navHome),
          _Tab.sell => (Icons.point_of_sale_outlined, Icons.point_of_sale, l10n.navSell),
          _Tab.spend => (Icons.receipt_long_outlined, Icons.receipt_long, l10n.navSpend),
          _Tab.stock => (Icons.inventory_2_outlined, Icons.inventory_2, l10n.navStock),
          _Tab.more => (Icons.more_horiz, Icons.more_horiz, l10n.navMore),
        },
    ];
    // Keep every visited tab alive so switching doesn't reload or lose scroll position.
    final content = IndexedStack(
      index: index,
      children: [
        for (final t in tabs) _visited.contains(t) ? KeyedSubtree(key: ValueKey(t), child: _page(t)) : const SizedBox.shrink(),
      ],
    );

    // BottomNavigationBar and NavigationRail need at least two items; a role
    // left with one tab (inventory staff while Stock is off) gets it bare.
    if (tabs.length < 2) return Scaffold(body: content);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (WindowSize.fromWidth(constraints.maxWidth).isCompact) {
          return Scaffold(
            body: content,
            bottomNavigationBar: BottomNavigationBar(
              type: BottomNavigationBarType.fixed, // 4+ items would default to "shifting"
              currentIndex: index,
              onTap: select,
              selectedItemColor: CustomColors.actionPrimaryDefault,
              unselectedItemColor: CustomColors.iconDefault,
              items: [
                for (final (icon, selected, label) in destinations)
                  BottomNavigationBarItem(icon: Icon(icon), activeIcon: Icon(selected), label: label),
              ],
            ),
          );
        }
        final rail = NavigationRail(
          selectedIndex: index,
          onDestinationSelected: select,
          labelType: NavigationRailLabelType.all,
          selectedIconTheme: const IconThemeData(color: CustomColors.actionPrimaryDefault),
          selectedLabelTextStyle: TextStyle(
            fontSize: AppSizer.sp14,
            fontWeight: FontWeight.w700,
            color: CustomColors.actionPrimaryDefault,
          ),
          unselectedIconTheme: const IconThemeData(color: CustomColors.iconDefault),
          // Without this M2 falls back to the theme's bodyLarge (20, w900).
          unselectedLabelTextStyle: TextStyle(
            fontSize: AppSizer.sp14,
            fontWeight: FontWeight.w400,
            color: CustomColors.iconDefault,
          ),
          destinations: [
            for (final (icon, selected, label) in destinations)
              NavigationRailDestination(
                icon: Icon(icon),
                selectedIcon: Icon(selected),
                label: Text(label),
              ),
          ],
        );
        return Scaffold(
          body: Row(
            children: [
              // Scrolls when the window is short (e.g. keyboard open on a
              // tablet) instead of overflowing; fills the height otherwise.
              LayoutBuilder(
                builder: (context, railConstraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: railConstraints.maxHeight),
                    child: IntrinsicHeight(child: rail),
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: content),
            ],
          ),
        );
      },
    );
  }
}
