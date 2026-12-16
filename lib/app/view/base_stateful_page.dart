import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../model/network/error_model.dart';
import '../model/network/my_response.dart';
import '../viewmodel/auth/auth_view_model.dart';
import 'widgets/alert_dialog.dart';

abstract class BaseStatefulPage extends StatefulWidget {
  const BaseStatefulPage({super.key});
}

/// Builds the Scaffold and offers shared dialogs, snackbars and loading UI.
///
/// Override [body], and usually [appbar] and [urgentError]. When
/// [urgentError] reports 401/403, [showErrorAlertDialog] shows "session
/// expired" and runs [onSessionExpired] instead of the normal error.
abstract class BaseStatefulState<T extends BaseStatefulPage> extends State<T> {
  bool _isDialogShowing = false;

  PreferredSizeWidget? appbar() => null;

  Widget body();

  ErrorModel? urgentError() => null;

  Widget? floatingActionButton() => null;

  Color? backgroundColor() => null;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: appbar(),
        backgroundColor: backgroundColor(),
        floatingActionButton: floatingActionButton(),
        body: SafeArea(child: body()),
      );

  Future<void> showErrorAlertDialog<R>({
    required MyResponse<dynamic, dynamic> response,
  }) async {
    if (_isDialogShowing || !mounted) return;
    final urgent = urgentError();
    final isUrgent = urgent?.isUrgent ?? false;
    final l10n = context.l10n;

    _isDialogShowing = true;
    await showDialog<R>(
      context: context,
      barrierDismissible: !isUrgent,
      builder: (dialogContext) => AppAlertDialog(
        title: isUrgent ? l10n.sessionExpiredTitle : l10n.errorTitle,
        description: isUrgent
            ? (urgent?.errorMessage ?? l10n.sessionExpiredMessage)
            : errorMessageOf(response.error),
        showCloseButton: !isUrgent,
        showCancelButton: false,
        confirmButtonText: l10n.actionOk,
        onConfirmPressed: () => Navigator.of(dialogContext).pop(),
      ),
    );
    _isDialogShowing = false;

    if (!mounted) return;
    if (isUrgent) await onSessionExpired();
  }

  /// Default: clear the session and go back to the first route, where
  /// `AuthGate` then shows the login page.
  Future<void> onSessionExpired() async {
    await context.read<AuthViewModel>().logout();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void showSnackBarMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget buildLoadingIndicator() => const Positioned.fill(
        child: ColoredBox(
          color: Color(0x33000000),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
}
