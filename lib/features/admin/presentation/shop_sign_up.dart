import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/ui/state_views.dart';
import '../application/shop_admin_providers.dart';
import '../domain/shop_registration.dart';
import 'shop_form_dialog.dart';

/// On the sign-in page: a new user asks for an account and a shop.
class RegisterShopButton extends ConsumerWidget {
  const RegisterShopButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      key: const ValueKey('register-shop'),
      icon: const Icon(Icons.add_business_outlined),
      label: const Text('Register your shop'),
      onPressed: () async {
        final saved = await showDialog<ShopRegistration>(
          context: context,
          builder: (_) => ShopFormDialog(
            title: 'Register your shop',
            intro: 'The admin checks your details first. You can sign in once '
                'your shop is approved.',
            submitLabel: 'Send for approval',
            onSubmit: (a) => ref.read(shopAdminProvider).request(a),
          ),
        );
        if (saved == null || !context.mounted) return;
        ref.invalidate(_demoAccountsProvider);
        showResultSnackBar(
            context, '${saved.application.shopName} was sent for approval.');
      },
    );
  }
}

/// The demo store is read again each time the sign-in page opens.
final _demoAccountsProvider = Provider.autoDispose<List<ShopRegistration>>(
    (ref) => ref.watch(demoShopAdminProvider).accounts);

/// Demo mode: sign in as a registered shop owner, or see why not yet.
class RegisteredShopTiles extends ConsumerWidget {
  const RegisteredShopTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(children: [
      for (final r in ref.watch(_demoAccountsProvider))
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: ListTile(
              key: ValueKey('shop-account-${r.application.email}'),
              minTileHeight: 64,
              leading: const CircleAvatar(child: Icon(Icons.storefront)),
              title: Text(r.application.shopName),
              subtitle: Text([
                r.application.ownerName,
                if (r.status != RegistrationStatus.approved) r.status.label,
                if (r.reason.isNotEmpty) r.reason,
              ].join(' · ')),
              trailing: Icon(r.status == RegistrationStatus.approved
                  ? Icons.chevron_right
                  : Icons.lock_outline),
              onTap: () {
                try {
                  ref
                      .read(sessionProvider.notifier)
                      .start(ref.read(demoShopAdminProvider).signIn(r.id));
                } on RegistrationException catch (e) {
                  showResultSnackBar(context, e.message, isError: true);
                }
              },
            ),
          ),
        ),
    ]);
  }
}
