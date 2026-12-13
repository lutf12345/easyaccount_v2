import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'destinations.dart';
import 'theme.dart';

/// Responsive frame around every page:
/// - phone (< 600 px): bottom navigation bar plus a "More" sheet
/// - tablet (600–1024 px): collapsed navigation rail
/// - desktop (≥ 1024 px): extended sidebar with labels
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
    this.destinations = appDestinations,
  });

  final String location;
  final Widget child;
  final List<AppDestination> destinations;

  int get _selectedIndex {
    final i = destinations.indexWhere((d) => location.startsWith(d.path));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < Breakpoints.compact) return _buildPhone(context);
    return _buildWide(context, extended: width >= Breakpoints.expanded);
  }

  Widget _buildWide(BuildContext context, {required bool extended}) {
    final current = destinations[_selectedIndex];
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: extended,
            minExtendedWidth: 220,
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => context.go(destinations[i].path),
            labelType: extended
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.all,
            leading: _Brand(extended: extended),
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: Text(d.label),
                ),
            ],
          ),
          Expanded(
            child: Column(
              children: [
                _TopBar(title: current.label),
                const Divider(height: 1, color: BBColors.border),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhone(BuildContext context) {
    final bar = destinations.where((d) => d.showInBottomBar).toList();
    final current = destinations[_selectedIndex];
    final barIndex = bar.indexOf(current);
    // Pages outside the bottom bar highlight the "More" item.
    final selected = barIndex < 0 ? bar.length : barIndex;

    return Scaffold(
      appBar: AppBar(title: Text(current.label)),
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) {
          if (i < bar.length) {
            context.go(bar[i].path);
          } else {
            _showMoreSheet(context, bar);
          }
        },
        destinations: [
          for (final d in bar)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
          const NavigationDestination(
            icon: Icon(Icons.menu),
            label: 'More',
          ),
        ],
      ),
    );
  }

  void _showMoreSheet(BuildContext context, List<AppDestination> inBar) {
    final rest = destinations.where((d) => !inBar.contains(d)).toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final d in rest)
              ListTile(
                leading: Icon(d.icon),
                title: Text(d.label),
                minTileHeight: 56,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.go(d.path);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lunch_dining, color: BBColors.orange, size: 32),
          if (extended) ...[
            const SizedBox(width: 8),
            const Text(
              'BurgerBoss',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BBColors.card,
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              // Business switcher and user menu arrive with auth in Phase 1.
            ],
          ),
        ),
      ),
    );
  }
}
