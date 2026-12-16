import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_providers.dart';
import '../core/auth/permissions.dart';
import '../core/ui/state_views.dart';
import '../features/accounting/presentation/accounting_page.dart';
import '../features/admin/presentation/admin_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/customers/presentation/customers_page.dart';
import '../features/suppliers/presentation/suppliers_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/expenses/presentation/expenses_page.dart';
import '../features/inventory/presentation/inventory_page.dart';
import '../features/products/presentation/products_page.dart';
import '../features/reports/presentation/reports_page.dart';
import '../features/sales/presentation/sales_page.dart';
import '../features/settings/presentation/settings_page.dart';
import 'app_shell.dart';
import 'destinations.dart';

const loginPath = '/login';

/// Pages that exist so far. Sections not listed show [NotBuiltYetPage].
final _builtPages = <String, Widget Function()>{
  '/dashboard': () => const DashboardPage(),
  '/sales': () => const SalesPage(),
  '/products': () => const ProductsPage(),
  '/inventory': () => const InventoryPage(),
  '/accounting': () => const AccountingPage(),
  '/suppliers': () => const SuppliersPage(),
  '/customers': () => const CustomersPage(),
  '/expenses': () => const ExpensesPage(),
  '/reports': () => const ReportsPage(),
  '/settings': () => const SettingsPage(),
  '/admin': () => const AdminPage(),
};

/// First section the user may open, used after sign-in and when they try
/// to open a section they lack permission for.
String homePathFor(Set<Permission> granted) {
  for (final d in appDestinations) {
    if (d.visibleWith(granted)) return d.path;
  }
  return loginPath;
}

/// Pure redirect rule, separated from GoRouter for testing.
String? redirectFor({
  required String location,
  required bool signedIn,
  required Set<Permission> granted,
}) {
  final atLogin = location == loginPath;
  if (!signedIn) return atLogin ? null : loginPath;
  if (atLogin || location == '/') return homePathFor(granted);
  for (final d in appDestinations) {
    if (location.startsWith(d.path) && !d.visibleWith(granted)) {
      return homePathFor(granted);
    }
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects when the session or permissions change, without
  // rebuilding the router (which would reset navigation).
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.listen(currentPermissionsProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      location: state.uri.path,
      signedIn: ref.read(sessionProvider) != null,
      granted: ref.read(currentPermissionsProvider),
    ),
    routes: [
      GoRoute(
        path: loginPath,
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: LoginPage()),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          for (final d in appDestinations)
            GoRoute(
              path: d.path,
              pageBuilder: (context, state) => NoTransitionPage(
                child: _builtPages[d.path]?.call() ??
                    NotBuiltYetPage(destination: d),
              ),
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Shown for sections whose phase has not been built. It deliberately shows
/// no figures, so nothing here can be mistaken for real data.
class NotBuiltYetPage extends StatelessWidget {
  const NotBuiltYetPage({super.key, required this.destination});

  final AppDestination destination;

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: destination.icon,
      title: '${destination.label} is not built yet',
      message: 'Planned for Phase ${destination.phase} of the roadmap.',
    );
  }
}
