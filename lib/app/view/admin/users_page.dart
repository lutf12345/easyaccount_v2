import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../model/admin/admin_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/admin_repository.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/admin/users_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/alert_dialog.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/role_labels.dart';

enum _UserAction { approve, disable, enable, makeAdmin, removeAdmin }

extension AccountStatusLabel on AccountStatus {
  String label(BuildContext context) => switch (this) {
        AccountStatus.pending => context.l10n.userStatusPending,
        AccountStatus.active => context.l10n.userStatusActive,
        AccountStatus.disabled => context.l10n.userStatusDisabled,
      };
}

/// System admins only: approve new sign-ups, disable or re-enable accounts,
/// and choose other admins. The database checks every action again.
class UsersPage extends BaseStatefulPage {
  const UsersPage({super.key});

  static Future<void> open(BuildContext context, {AdminRepository? repository}) async {
    String? me;
    try {
      me = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      me = null; // not initialised (tests)
    }
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => UsersViewModel(myUserId: me, repository: repository),
        child: const UsersPage(),
      ),
    ));
  }

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends BaseStatefulState<UsersPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<UsersViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.usersTitle));

  List<_UserAction> _actionsFor(AppUserModel u) => switch (u.status) {
        AccountStatus.pending => const [_UserAction.approve, _UserAction.disable],
        AccountStatus.active => [
            _UserAction.disable,
            u.isAdmin ? _UserAction.removeAdmin : _UserAction.makeAdmin,
          ],
        AccountStatus.disabled => const [_UserAction.enable],
      };

  String _actionLabel(_UserAction a) {
    final l10n = context.l10n;
    return switch (a) {
      _UserAction.approve => l10n.actionApprove,
      _UserAction.disable => l10n.actionDisableUser,
      _UserAction.enable => l10n.actionEnableUser,
      _UserAction.makeAdmin => l10n.actionMakeAdmin,
      _UserAction.removeAdmin => l10n.actionRemoveAdmin,
    };
  }

  Future<bool> _confirm({required String title, String? description, required String confirm, bool danger = false}) async {
    final ok = await AppAlertDialog.show<bool>(
      context,
      AppAlertDialog(
        title: title,
        description: description,
        confirmButtonText: confirm,
        confirmButtonTheme: danger ? ExpandedButtonTheme.error : ExpandedButtonTheme.primary,
      ),
    );
    return ok == true;
  }

  Future<void> _onAction(AppUserModel u, _UserAction action) async {
    final l10n = context.l10n;
    final vm = context.read<UsersViewModel>();
    final name = u.displayName;
    switch (action) {
      case _UserAction.approve:
        if (await _confirm(title: l10n.approveUserTitle(name), description: l10n.approveUserMessage, confirm: l10n.actionApprove)) {
          await vm.approve(u);
        }
      case _UserAction.disable:
        final reason = await AppAlertDialog.show<String>(context, _DisableDialog(name: name));
        if (reason != null) await vm.disable(u, reason: reason);
      case _UserAction.enable:
        if (await _confirm(title: l10n.enableUserTitle(name), description: l10n.approveUserMessage, confirm: l10n.actionEnableUser)) {
          await vm.enable(u);
        }
      case _UserAction.makeAdmin:
        if (await _confirm(title: l10n.makeAdminTitle(name), description: l10n.makeAdminMessage, confirm: l10n.actionMakeAdmin)) {
          await vm.setAdmin(u, true);
        }
      case _UserAction.removeAdmin:
        if (await _confirm(title: l10n.removeAdminTitle(name), confirm: l10n.actionRemoveAdmin, danger: true)) {
          await vm.setAdmin(u, false);
        }
    }
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<UsersViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<UsersViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<UsersViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<UsersViewModel>();
    final textTheme = Theme.of(context).textTheme;
    final users = vm.visible;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp16, AppSizer.sp16, AppSizer.sp48),
            children: [
              ResponsiveCenter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(l10n.usersSubtitle, style: textTheme.bodyMedium?.copyWith(color: CustomColors.textSecondary)),
                  SizedBox(height: AppSizer.sp12),
                  CustomTextFormField(
                    '',
                    hintText: l10n.usersSearchHint,
                    prefixIcon: const Icon(Icons.search),
                    textInputAction: TextInputAction.search,
                    autoCorrect: false,
                    marginBottom: 0,
                    onChanged: context.read<UsersViewModel>().setQuery,
                  ),
                  SizedBox(height: AppSizer.sp12),
                  Wrap(
                    spacing: AppSizer.sp8,
                    runSpacing: AppSizer.sp8,
                    children: [
                      for (final s in AccountStatus.values)
                        AppChoiceChip(
                          label: Text('${s.label(context)} (${vm.countOf(s)})'),
                          selected: vm.filter == s,
                          onSelected: (_) => context.read<UsersViewModel>().setFilter(s),
                        ),
                    ],
                  ),
                  SizedBox(height: AppSizer.sp12),
                  if (users.isEmpty && !vm.isLoading)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSizer.sp24),
                      child: Text(
                        l10n.usersEmpty,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(color: CustomColors.textSecondary),
                      ),
                    )
                  else if (users.isNotEmpty)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        for (final (i, u) in users.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          _UserTile(
                            user: u,
                            isMe: u.userId == vm.myUserId,
                            actions: u.userId == vm.myUserId ? const [] : _actionsFor(u),
                            actionLabel: _actionLabel,
                            onAction: (a) => _onAction(u, a),
                          ),
                        ],
                      ]),
                    ),
                ]),
              ),
            ],
          ),
        ),
        if (vm.isLoading || vm.isSaving) buildLoadingIndicator(),
      ],
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.user,
    required this.isMe,
    required this.actions,
    required this.actionLabel,
    required this.onAction,
  });

  final AppUserModel user;
  final bool isMe;
  final List<_UserAction> actions;
  final String Function(_UserAction) actionLabel;
  final ValueChanged<_UserAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final secondary = textTheme.bodyMedium?.copyWith(color: CustomColors.textSecondary, fontSize: AppSizer.sp14);
    final role = user.role;
    final shop = user.companyName == null
        ? l10n.userNoShop
        : [user.companyName!, if (role != null) role.label(context)].join(' · ');
    final details = [
      if (user.fullName != null && user.fullName != user.email) user.fullName!,
      shop,
      if (user.signedUpAt != null) l10n.userSignedUp(DateFormat.yMMMd(locale).format(user.signedUpAt!)),
      if (user.status == AccountStatus.disabled && user.reason != null) l10n.accountDisabledReason(user.reason!),
    ];
    final title = [
      user.email ?? user.fullName ?? '—',
      if (isMe) l10n.youLabel,
    ].join(' ');

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: user.status == AccountStatus.disabled ? CustomColors.iconDefault : CustomColors.primaryColor,
        child: Icon(
          user.isAdmin ? Icons.admin_panel_settings_outlined : Icons.person_outline,
          color: Colors.white,
        ),
      ),
      title: Row(children: [
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              color: CustomColors.textSecondary,
              fontSize: AppSizer.sp17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (user.isAdmin) ...[
          SizedBox(width: AppSizer.sp8),
          Text(
            l10n.adminBadge,
            style: textTheme.labelMedium?.copyWith(color: CustomColors.primaryColor, fontWeight: FontWeight.w700),
          ),
        ],
      ]),
      subtitle: Text(details.join('\n'), style: secondary),
      isThreeLine: details.length > 1,
      trailing: actions.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (actions.first == _UserAction.approve)
                TextButton(onPressed: () => onAction(_UserAction.approve), child: Text(l10n.actionApprove)),
              PopupMenuButton<_UserAction>(
                onSelected: onAction,
                itemBuilder: (_) => [
                  for (final a in actions)
                    PopupMenuItem(
                      value: a,
                      child: Text(
                        actionLabel(a),
                        style: a == _UserAction.disable || a == _UserAction.removeAdmin
                            ? const TextStyle(color: CustomColors.textCritcal)
                            : null,
                      ),
                    ),
                ],
              ),
            ]),
    );
  }
}

/// Asks for an optional reason; pops it ('' when left empty) or null on cancel.
class _DisableDialog extends StatefulWidget {
  const _DisableDialog({required this.name});

  final String name;

  @override
  State<_DisableDialog> createState() => _DisableDialogState();
}

class _DisableDialogState extends State<_DisableDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppAlertDialog(
      title: l10n.disableUserTitle(widget.name),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.disableUserMessage),
          SizedBox(height: AppSizer.sp16),
          CustomTextFormField(
            l10n.disableReasonLabel,
            controller: _reason,
            maxLength: 300,
            maxLines: 2,
            marginBottom: 0,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
      confirmButtonText: l10n.actionDisableUser,
      confirmButtonTheme: ExpandedButtonTheme.error,
      onConfirmPressed: () => Navigator.of(context).pop(_reason.text.trim()),
    );
  }
}
