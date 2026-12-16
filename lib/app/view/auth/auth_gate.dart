import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import 'account_gate.dart';
import 'login_page.dart';

/// App root: login while signed out, otherwise the account check
/// ([AccountGate]) and then the company flow.
///
/// Swapping the child on sign-in/out also drops every page state below it,
/// so nothing from the previous user stays on screen.
///
/// With `SKIP_LOGIN` (dev) there is no login page: the VM signs in
/// anonymously and this shows progress or the error instead.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    context.read<AuthViewModel>().start();
  }

  @override
  Widget build(BuildContext context) {
    final isSignedIn = context.select<AuthViewModel, bool>((vm) => vm.isSignedIn);
    if (isSignedIn) return const AccountGate();
    return context.read<AuthViewModel>().skipLogin ? const _AutoSignInPage() : const LoginPage();
  }
}

/// Dev "skip login": spinner while signing in anonymously, or the error
/// with a retry button.
class _AutoSignInPage extends StatelessWidget {
  const _AutoSignInPage();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isBusy = context.select<AuthViewModel, bool>((vm) => vm.isSubmitting);
    final response = context.select<AuthViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    final failed = !isBusy && response.status == ResponseStatus.ERROR;

    return Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizer.sp24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!failed) ...[
                  const CircularProgressIndicator(),
                  SizedBox(height: AppSizer.sp16),
                  Text(l10n.skipLoginSigningIn, textAlign: TextAlign.center),
                ] else ...[
                  Icon(Icons.lock_outline, size: AppSizer.sp48, color: CustomColors.iconDefault),
                  SizedBox(height: AppSizer.sp12),
                  Text(errorMessageOf(response.error), textAlign: TextAlign.center),
                  SizedBox(height: AppSizer.sp16),
                  OutlinedButton(
                    onPressed: () => context.read<AuthViewModel>().signInAnonymously(),
                    child: Text(l10n.actionRetry),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
