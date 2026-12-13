import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import 'pos_view.dart';
import 'sales_history_view.dart';

/// Sales section: the register and the sales history.
class SalesPage extends ConsumerWidget {
  const SalesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSell = ref.watch(currentPermissionsProvider).contains(Permission.salesCreate);
    if (!canSell) return const SalesHistoryView();
    return const DefaultTabController(
      length: 2,
      child: Column(children: [
        TabBar(
          tabs: [
            Tab(icon: Icon(Icons.point_of_sale), text: 'Register'),
            Tab(icon: Icon(Icons.history), text: 'History'),
          ],
        ),
        Expanded(
          child: TabBarView(
            physics: NeverScrollableScrollPhysics(),
            children: [PosView(), SalesHistoryView()],
          ),
        ),
      ]),
    );
  }
}
