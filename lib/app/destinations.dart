import 'package:flutter/material.dart';

import '../core/auth/permissions.dart';

/// A top-level section of the app (PRD section 5, Main Navigation).
class AppDestination {
  const AppDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.phase,
    required this.requiresAnyOf,
    this.showInBottomBar = false,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Roadmap phase that delivers this section (docs/PLAN.md section 10).
  final int phase;

  /// The section is shown to users holding at least one of these.
  final Set<Permission> requiresAnyOf;

  bool visibleWith(Set<Permission> granted) =>
      requiresAnyOf.any(granted.contains);

  /// Shown directly in the phone bottom bar; the rest go under "More".
  final bool showInBottomBar;
}

/// All sections in sidebar order. Each is shown only to users with a matching permission.
const appDestinations = <AppDestination>[
  AppDestination(
    path: '/dashboard',
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
    phase: 1,
    requiresAnyOf: {Permission.dashboardView},
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/sales',
    label: 'Sales',
    icon: Icons.point_of_sale_outlined,
    selectedIcon: Icons.point_of_sale,
    phase: 2,
    requiresAnyOf: {Permission.salesCreate, Permission.salesViewAll},
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/products',
    label: 'Products',
    icon: Icons.lunch_dining_outlined,
    selectedIcon: Icons.lunch_dining,
    phase: 2,
    requiresAnyOf: {Permission.productsManage},
  ),
  AppDestination(
    path: '/inventory',
    label: 'Inventory',
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2,
    phase: 3,
    requiresAnyOf: {Permission.inventoryManage},
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/expenses',
    label: 'Expenses',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
    phase: 2,
    requiresAnyOf: {Permission.expensesCreate, Permission.expensesApprove},
    showInBottomBar: true,
  ),
  AppDestination(
    path: '/accounting',
    label: 'Accounting',
    icon: Icons.account_balance_outlined,
    selectedIcon: Icons.account_balance,
    phase: 4,
    requiresAnyOf: {Permission.accountingView},
  ),
  AppDestination(
    path: '/suppliers',
    label: 'Suppliers',
    icon: Icons.local_shipping_outlined,
    selectedIcon: Icons.local_shipping,
    phase: 5,
    requiresAnyOf: {Permission.suppliersManage},
  ),
  AppDestination(
    path: '/customers',
    label: 'Customers',
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront,
    phase: 5,
    requiresAnyOf: {Permission.customersManage},
  ),
  AppDestination(
    path: '/reports',
    label: 'Reports',
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart,
    phase: 6,
    requiresAnyOf: {Permission.reportsOperational, Permission.reportsFinancial},
  ),
  AppDestination(
    path: '/settings',
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    phase: 1,
    requiresAnyOf: {Permission.settingsManage},
  ),
  AppDestination(
    path: '/admin',
    label: 'Admin',
    icon: Icons.admin_panel_settings_outlined,
    selectedIcon: Icons.admin_panel_settings,
    phase: 6,
    requiresAnyOf: {Permission.platformAdmin},
  ),
];
