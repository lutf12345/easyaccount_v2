import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/ui/state_views.dart';
import '../../sales/domain/sale_calculator.dart';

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
        Text('Sales tax (SST)', style: text.titleMedium),
        const SizedBox(height: 8),
        const TaxSettingsCard(),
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

/// Owner sets whether SST is charged, the rate, and whether menu prices
/// already include it. New sales use the settings saved here.
class TaxSettingsCard extends ConsumerStatefulWidget {
  const TaxSettingsCard({super.key});

  @override
  ConsumerState<TaxSettingsCard> createState() => _TaxSettingsCardState();
}

class _TaxSettingsCardState extends ConsumerState<TaxSettingsCard> {
  late TaxSettings _saved = ref.read(taxSettingsProvider);
  late bool _enabled = _saved.enabled;
  late bool _inclusive = _saved.pricesIncludeTax;
  late final _rate = TextEditingController(
      text: _saved.enabled ? '${_saved.ratePercent}' : '6');
  String? _error;

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  void _save() {
    final rate = num.tryParse(_rate.text.trim());
    if (_enabled && (rate == null || rate <= 0 || rate > 100)) {
      setState(() => _error = 'Enter a rate between 0 and 100, e.g. 6.');
      return;
    }
    final settings = _enabled
        ? TaxSettings(enabled: true, ratePercent: rate!, pricesIncludeTax: _inclusive)
        : TaxSettings.off;
    ref.read(taxSettingsProvider.notifier).update(settings);
    setState(() {
      _saved = settings;
      _error = null;
    });
    showResultSnackBar(context, 'Tax settings saved: $settings.');
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(
            key: const ValueKey('tax-enabled'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Charge SST on sales'),
            subtitle: const Text('Off by default. Turn on only if the business is '
                'registered for SST.'),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          if (_enabled) ...[
            SizedBox(
              width: 200,
              child: TextField(
                key: const ValueKey('tax-rate'),
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: 'Rate (%)', suffixText: '%', errorText: _error),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Menu prices already include SST'),
              value: _inclusive,
              onChanged: (v) => setState(() => _inclusive = v),
            ),
          ],
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: const Text('Save tax settings')),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}
