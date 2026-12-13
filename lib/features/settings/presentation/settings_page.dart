import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/ui/state_views.dart';

/// Owner-only: which permissions managers and cashiers have.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(permissionPolicyProvider);
    final session = ref.watch(sessionProvider);
    final text = Theme.of(context).textTheme;
    final configurable = Permission.values.where((p) => !p.ownerOnly).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Business', style: text.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.storefront),
            title: Text(session?.business.name ?? ''),
            subtitle: const Text('Currency: Malaysian Ringgit (RM)'),
          ),
        ),
        const SizedBox(height: 24),
        Text('Roles and permissions', style: text.titleMedium),
        const SizedBox(height: 4),
        const Text(
          'The owner always has full access. Changes apply immediately and '
          'are recorded in the audit log.',
          style: TextStyle(color: BBColors.muted),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Permission')),
                DataColumn(label: Text('Manager')),
                DataColumn(label: Text('Cashier')),
              ],
              rows: [
                for (final p in configurable)
                  DataRow(cells: [
                    DataCell(Text(p.description)),
                    for (final role in [Role.manager, Role.cashier])
                      DataCell(Checkbox(
                        key: ValueKey('perm-${role.name}-${p.code}'),
                        value: policy.allows(role, p),
                        semanticLabel: '${role.label}: ${p.description}',
                        onChanged: (v) {
                          try {
                            ref
                                .read(permissionPolicyProvider.notifier)
                                .setGrant(role, p, v ?? false);
                          } catch (e) {
                            showResultSnackBar(context, '$e', isError: true);
                          }
                        },
                      )),
                  ]),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
