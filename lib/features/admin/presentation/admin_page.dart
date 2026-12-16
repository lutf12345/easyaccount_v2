import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/ui/state_views.dart';
import '../application/shop_admin_providers.dart';
import '../domain/shop_registration.dart';
import 'shop_form_dialog.dart';

final _date = DateFormat('d MMM yyyy');

/// App admin only: approve new users, register shops, suspend and restore.
class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  Future<void> _register(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider)!;
    final saved = await showDialog<ShopRegistration>(
      context: context,
      builder: (_) => ShopFormDialog(
        title: 'Register a shop',
        intro: 'The shop is approved straight away and starts with empty books.',
        submitLabel: 'Register shop',
        onSubmit: (a) => ref.read(shopAdminProvider).register(session, a),
      ),
    );
    if (saved == null || !context.mounted) return;
    ref.invalidate(shopRegistrationsProvider);
    showResultSnackBar(context, '${saved.application.shopName} is registered.');
  }

  Future<void> _run(BuildContext context, WidgetRef ref,
      Future<ShopRegistration> Function() action, String done) async {
    try {
      final r = await action();
      if (context.mounted) showResultSnackBar(context, '${r.application.shopName} $done.');
    } catch (e) {
      if (context.mounted) showResultSnackBar(context, '$e', isError: true);
    }
    if (context.mounted) ref.invalidate(shopRegistrationsProvider);
  }

  Future<void> _withReason(BuildContext context, WidgetRef ref, ShopRegistration r,
      {required bool suspend}) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(
        title: '${suspend ? 'Suspend' : 'Reject'} ${r.application.shopName}?',
        message: suspend
            ? 'Nobody in this shop can use the app until you restore it. Its records are kept.'
            : 'They can correct their details and ask again.',
        action: suspend ? 'Suspend' : 'Reject',
      ),
    );
    if (reason == null || !context.mounted) return;
    final admin = ref.read(shopAdminProvider);
    final session = ref.read(sessionProvider)!;
    await _run(
        context,
        ref,
        () => suspend ? admin.suspend(session, r.id, reason) : admin.reject(session, r.id, reason),
        suspend ? 'is suspended' : 'was rejected');
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref, ShopRegistration r) {
    final admin = ref.read(shopAdminProvider);
    final session = ref.read(sessionProvider);
    if (session == null) return const [];
    final email = r.application.email;
    return switch (r.status) {
      RegistrationStatus.pending => [
          FilledButton(
            key: ValueKey('approve-$email'),
            onPressed: () => _run(context, ref, () => admin.approve(session, r.id), 'is approved'),
            child: const Text('Approve'),
          ),
          OutlinedButton(
            key: ValueKey('reject-$email'),
            onPressed: () => _withReason(context, ref, r, suspend: false),
            child: const Text('Reject'),
          ),
        ],
      RegistrationStatus.approved => [
          OutlinedButton(
            key: ValueKey('suspend-$email'),
            onPressed: () => _withReason(context, ref, r, suspend: true),
            child: const Text('Suspend'),
          ),
        ],
      RegistrationStatus.suspended => [
          OutlinedButton(
            key: ValueKey('restore-$email'),
            onPressed: () =>
                _run(context, ref, () => admin.restore(session, r.id), 'is active again'),
            child: const Text('Restore'),
          ),
        ],
      RegistrationStatus.rejected => const [],
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return ref.watch(shopRegistrationsProvider).when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
              message: '$e', onRetry: () => ref.invalidate(shopRegistrationsProvider)),
          data: (all) {
            bool isWaiting(ShopRegistration r) => r.status == RegistrationStatus.pending;
            final waiting = all.where(isWaiting).toList();
            final decided = all.where((r) => !isWaiting(r)).toList();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const ValueKey('admin-register'),
                  onPressed: () => _register(context, ref),
                  icon: const Icon(Icons.add_business_outlined),
                  label: const Text('Register a shop'),
                ),
              ),
              const SizedBox(height: 24),
              Text('Waiting for approval (${waiting.length})', style: text.titleMedium),
              const SizedBox(height: 8),
              if (waiting.isEmpty)
                const Text('Nobody is waiting. New users ask from the sign-in page.'),
              for (final r in waiting) _ShopCard(r, actions: _actions(context, ref, r)),
              const SizedBox(height: 24),
              Text('Registered shops', style: text.titleMedium),
              const SizedBox(height: 8),
              if (decided.isEmpty) const Text('No other shops are registered yet.'),
              for (final r in decided) _ShopCard(r, actions: _actions(context, ref, r)),
            ]);
          },
        );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard(this.registration, {required this.actions});

  final ShopRegistration registration;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final a = r.application;
    final text = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a.shopName, style: text.titleMedium),
          const SizedBox(height: 4),
          Text('${a.ownerName} · ${a.email} · ${a.phone}'),
          if (a.registrationNo.isNotEmpty) Text('SSM ${a.registrationNo}'),
          if (a.address.isNotEmpty) Text(a.address),
          const SizedBox(height: 4),
          Text(
            r.status == RegistrationStatus.pending
                ? 'Asked on ${_date.format(r.requestedAt)}'
                : '${r.status.label} since ${_date.format(r.decidedAt!)}'
                    '${r.reason.isEmpty ? '' : ': ${r.reason}'}',
            style: text.bodySmall,
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ]),
      ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.message, required this.action});

  final String title;
  final String message;
  final String action;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.message),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('admin-reason'),
              controller: _reason,
              decoration: InputDecoration(
                  labelText: 'Reason (the shop owner sees this)', errorText: _error),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            key: const ValueKey('admin-reason-ok'),
            onPressed: () {
              if (_reason.text.trim().isEmpty) {
                setState(() => _error = 'Give a reason.');
                return;
              }
              Navigator.pop(context, _reason.text);
            },
            child: Text(widget.action),
          ),
        ],
      );
}
