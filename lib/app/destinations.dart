import 'package:flutter/material.dart';

/// A top-level section of the app (PRD section 5, Main Navigation).
class AppDestination {
  const AppDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.phase,
    this.showInBottomBar = false,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Roadmap phase that delivers this section (docs/PLAN.md section 10).
  final int phase;

  /// Shown directly in the phone bottom bar; the rest go under "More".
  final bool showInBottomBar;
}

/// All sections in sidebar order. Role-based filtering is added in Phase 1.
const appDestinations = <AppDestination>[
  AppDestination(
    path: '/dashboard',
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
    phase: 1,
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/sales',
    label: 'Sales',
    icon: Icons.point_of_sale_outlined,
    selectedIcon: Icons.point_of_sale,
    phase: 2,
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/products',
    label: 'Products',
    icon: Icons.lunch_dining_outlined,
    selectedIcon: Icons.lunch_dining,
    phase: 2,
  ),
  AppDestination(
    path: '/inventory',
    label: 'Inventory',
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2,
    phase: 3,
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/expenses',
    label: 'Expenses',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
    phase: 2,
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/accounting',
    label: 'Accounting',
    icon: Icons.account_balance_outlined,
    selectedIcon: Icons.account_balance,
    phase: 4,
  ),
  AppDestination(
    path: '/employees',
    label: 'Employees',
    icon: Icons.badge_outlined,
    selectedIcon: Icons.badge,
    phase: 5,
  ),
  AppDestination(
    path: '/suppliers',
    label: 'Suppliers',
    icon: Icons.local_shipping_outlined,
    selectedIcon: Icons.local_shipping,
    phase: 5,
  ),
  AppDestination(
    path: '/reports',
    label: 'Reports',
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart,
    phase: 6,
  ),
  AppDestination(
    path: '/settings',
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    phase: 1,
  ),
];
