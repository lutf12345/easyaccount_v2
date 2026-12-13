import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/ui/state_views.dart';
import 'app_shell.dart';
import 'destinations.dart';

/// App router. Auth redirects and role guards are added in Phase 1.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/dashboard',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          for (final d in appDestinations)
            GoRoute(
              path: d.path,
              pageBuilder: (context, state) => NoTransitionPage(
                child: NotBuiltYetPage(destination: d),
              ),
            ),
        ],
      ),
    ],
  );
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
