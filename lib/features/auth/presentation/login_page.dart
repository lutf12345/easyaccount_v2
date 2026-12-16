import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/ui/state_views.dart';
import '../../admin/presentation/shop_sign_up.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  Role? _busy;

  Future<void> _signIn(Role role) async {
    setState(() => _busy = role);
    try {
      await ref.read(sessionProvider.notifier).signInAsDemo(role);
    } catch (e) {
      if (mounted) showResultSnackBar(context, 'Sign-in failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(authRepositoryProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lunch_dining, size: 56, color: BBColors.orange),
                const SizedBox(height: 8),
                Text('eazyAccounting',
                    textAlign: TextAlign.center,
                    style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 24),
                if (repo.isDemo) ...[
                  Card(
                    color: const Color(0xFFFFF7ED),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Demo mode: the database is not connected yet, so you '
                        'sign in as a built-in demo user. Data stays on this '
                        'device and resets when the app restarts.',
                        style: text.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final s in repo.demoSessions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: ListTile(
                          minTileHeight: 64,
                          leading: CircleAvatar(
                            backgroundColor: BBColors.charcoal,
                            foregroundColor: Colors.white,
                            child: Text(s.role.label[0]),
                          ),
                          title: Text('Continue as ${s.role.label}'),
                          subtitle: Text('${s.user.fullName} · ${s.business.name}'),
                          trailing: _busy == s.role
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.chevron_right),
                          onTap: _busy == null ? () => _signIn(s.role) : null,
                        ),
                      ),
                    ),
                  const RegisteredShopTiles(),
                ],
                const RegisterShopButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
