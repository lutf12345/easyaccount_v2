import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_providers.dart';
import 'destinations.dart';
import 'theme.dart';

/// Responsive frame around every page:
/// - phone (< 600 px): bottom navigation bar plus a "More" sheet
/// - tablet (600–1024 px): collapsed navigation rail
/// - desktop (≥ 1024 px): extended sidebar with labels
///
/// Only sections the signed-in user may open are shown.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final granted = ref.watch(currentPermissionsProvider);
    final visible =
        appDestinations.where((d) => d.visibleWith(granted)).toList();
    final index = visible.indexWhere((d) => location.startsWith(d.path));
    final current = index < 0 ? null : visible[index];
    final title = current?.label ?? 'eazyAccounting';

    final width = MediaQuery.sizeOf(context).width;
    if (width < Breakpoints.compact) {
      return _PhoneShell(
          visible: visible, current: current, title: title, child: child);
    }
    return _WideShell(
      visible: visible,
      selectedIndex: index < 0 ? null : index,
      extended: width >= Breakpoints.expanded,
      title: title,
      child: child,
    );
  }
}

class _WideShell extends StatelessWidget {
  const _WideShell({
    required this.visible,
    required this.selectedIndex,
    required this.extended,
    required this.title,
    required this.child,
  });

  final List<AppDestination> visible;
  final int? selectedIndex;
  final bool extended;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // NavigationRail needs at least two destinations; a user with a
          // single section (e.g. a cashier) gets the page without a rail.
          if (visible.length >= 2)
            NavigationRail(
              extended: extended,
              minExtendedWidth: 220,
              selectedIndex: selectedIndex,
              onDestinationSelected: (i) => context.go(visible[i].path),
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              leading: _Brand(extended: extended),
              destinations: [
                for (final d in visible)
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
                _TopBar(title: title),
                const Divider(height: 1, color: BBColors.border),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneShell extends StatelessWidget {
  const _PhoneShell({
    required this.visible,
    required this.current,
    required this.title,
    required this.child,
  });

  final List<AppDestination> visible;
  final AppDestination? current;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bar = visible.where((d) => d.showInBottomBar).toList();
    final rest = visible.where((d) => !d.showInBottomBar).toList();
    final items = bar.length + (rest.isEmpty ? 0 : 1);
    final barIndex = current == null ? -1 : bar.indexOf(current!);
    // Pages outside the bottom bar highlight the "More" item.
    final selected = barIndex >= 0 ? barIndex : (rest.isEmpty ? 0 : bar.length);

    return Scaffold(
      appBar: AppBar(title: Text(title), actions: const [UserMenuButton()]),
      body: child,
      // NavigationBar needs at least two items.
      bottomNavigationBar: items < 2
          ? null
          : NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: (i) {
                if (i < bar.length) {
                  context.go(bar[i].path);
                } else {
                  _showMoreSheet(context, rest);
                }
              },
              destinations: [
                for (final d in bar)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
                if (rest.isNotEmpty)
                  const NavigationDestination(
                      icon: Icon(Icons.menu), label: 'More'),
              ],
            ),
    );
  }

  void _showMoreSheet(BuildContext context, List<AppDestination> rest) {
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
              'eazyAccounting',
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
          padding: const EdgeInsets.only(left: 24, right: 8),
          child: Row(
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              const UserMenuButton(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows who is signed in, their role and business, and signs out.
class UserMenuButton extends ConsumerWidget {
  const UserMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session == null) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Account',
      icon: CircleAvatar(
        radius: 16,
        backgroundColor: BBColors.orange,
        foregroundColor: Colors.white,
        child: Text(session.user.fullName[0]),
      ),
      onSelected: (value) {
        if (value == 'sign_out') ref.read(sessionProvider.notifier).signOut();
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(session.user.fullName),
            subtitle: Text('${session.role.label} · ${session.business.name}'),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'sign_out',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Sign out'),
          ),
        ),
      ],
    );
  }
}
