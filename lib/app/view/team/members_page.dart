import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/team/team_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/team/members_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/role_labels.dart';
import '../widgets/alert_dialog.dart';
import '../widgets/app_menu.dart';

enum _MemberAction { role, remove }

/// The shop's people and their roles; the owner invites with a code.
class MembersPage extends BaseStatefulPage {
  const MembersPage({super.key});

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    String? me;
    try {
      me = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      me = null; // not initialised (tests)
    }
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => MembersViewModel(companyId: companyId, myUserId: me),
        child: const MembersPage(),
      ),
    ));
  }

  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends BaseStatefulState<MembersPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MembersViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() =>
      AppBar(title: Text(context.l10n.membersTitle));

  bool get _canManage =>
      context.read<CompanyViewModel>().state.can(Permission.members);

  @override
  Widget? floatingActionButton() => _canManage
      ? FloatingActionButton.extended(
          heroTag: 'members-fab',
          backgroundColor: CustomColors.actionPrimaryDefault,
          onPressed: _invite,
          icon: const Icon(Icons.person_add_alt),
          label: Text(context.l10n.actionInvite),
        )
      : null;

  Future<MemberRole?> _pickRole(String title, {MemberRole? current}) =>
      showDialog<MemberRole>(
        context: context,
        builder: (dialogContext) => AppAlertDialog(
          title: title,
          actions: const [],
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in MemberRole.assignable)
                // Explicit styles: ListTile's defaults render oversized here.
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  selected: r == current,
                  selectedColor: CustomColors.actionPrimaryDefault,
                  title: Text(
                    r.label(context),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: AppSizer.sp16,
                          fontWeight: FontWeight.w700,
                          color: r == current
                              ? CustomColors.actionPrimaryDefault
                              : CustomColors.textDefault,
                        ),
                  ),
                  subtitle: Text(
                    r.describe(context),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: AppSizer.sp14,
                          fontWeight: FontWeight.w400,
                          color: CustomColors.textSecondary,
                        ),
                  ),
                  trailing: r == current
                      ? const Icon(Icons.check,
                          color: CustomColors.actionPrimaryDefault)
                      : null,
                  onTap: () => Navigator.of(dialogContext).pop(r),
                ),
            ],
          ),
        ),
      );

  Future<void> _invite() async {
    final l10n = context.l10n;
    final role = await _pickRole(l10n.inviteRoleTitle);
    if (role == null || !mounted) return;
    final res = await context.read<MembersViewModel>().invite(role);
    final code = res.data;
    if (code == null || !mounted) return;
    await _showCode(code, role);
  }

  Future<void> _showCode(String code, MemberRole role) {
    final l10n = context.l10n;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        title: l10n.inviteCodeTitle,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          SelectableText(
            code,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontFamily: FontFamily.robotoMono.family,
                  letterSpacing: 4,
                  fontWeight: FontWeight.w700,
                ),
          ),
          SizedBox(height: AppSizer.sp12),
          Text(l10n.inviteCodeHint(role.label(context)),
              textAlign: TextAlign.center),
        ]),
        cancelButtonText: l10n.actionCopy,
        onCancelPressed: () async {
          await Clipboard.setData(ClipboardData(text: code));
          if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          showSnackBarMessage(l10n.copiedLabel);
        },
        confirmButtonText: l10n.actionOk,
        onConfirmPressed: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  Future<void> _onAction(MemberModel m, _MemberAction action) async {
    final l10n = context.l10n;
    final vm = context.read<MembersViewModel>();
    switch (action) {
      case _MemberAction.role:
        final role = await _pickRole(m.email ?? '', current: m.role);
        if (role != null && role != m.role) await vm.setRole(m, role);
      case _MemberAction.remove:
        final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AppAlertDialog(
            title: l10n.removeMemberTitle(m.email ?? ''),
            description: l10n.removeMemberMessage,
            confirmButtonText: l10n.actionRemoveMember,
            confirmButtonTheme: ExpandedButtonTheme.error,
          ),
        );
        if (ok == true) await vm.remove(m);
    }
  }

  @override
  Widget body() {
    _urgentErrorObservable =
        context.select<MembersViewModel, ErrorModel>((vm) => vm.urgentError);
    final response =
        context.select<MembersViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<MembersViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<MembersViewModel>();
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final canManage = _canManage;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
                AppSizer.sp16, AppSizer.sp16, AppSizer.sp16, AppSizer.sp96),
            children: [
              ResponsiveCenter(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.membersSubtitle,
                          style: textTheme.bodyMedium?.copyWith(
                            color: CustomColors.textSecondary,
                          )),
                      SizedBox(height: AppSizer.sp12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final (i, m) in vm.members.indexed) ...[
                            if (i > 0) const Divider(height: 1),
                            ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: CustomColors.primaryColor,
                                child: Icon(
                                  Icons.person_outline,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text(
                                [
                                  m.email ?? '—',
                                  if (m.userId == vm.myUserId) l10n.youLabel
                                ].join(' '),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: CustomColors.textSecondary,
                                      fontSize: AppSizer.sp17,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              subtitle: Text(
                                '${m.role.label(context)} · ${m.role.describe(context)}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: CustomColors.textSecondary,
                                      fontSize: AppSizer.sp14,
                                      fontWeight: FontWeight.w400,
                                    ),
                              ),
                              trailing: canManage && m.role != MemberRole.owner
                                  ? AppMenu<_MemberAction>(
                                      onSelected: (a) => _onAction(m, a),
                                      items: [
                                        AppMenuItem(
                                            _MemberAction.role, l10n.roleLabel),
                                        AppMenuItem(_MemberAction.remove,
                                            l10n.actionRemoveMember,
                                            destructive: true),
                                      ],
                                    )
                                  : null,
                            ),
                          ],
                        ]),
                      ),
                      if (canManage && vm.invites.isNotEmpty) ...[
                        Padding(
                          padding: EdgeInsets.only(
                              top: AppSizer.sp20,
                              bottom: AppSizer.sp8,
                              left: AppSizer.sp4),
                          child: Text(l10n.openInvites,
                              style: textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(children: [
                            for (final (i, inv) in vm.invites.indexed) ...[
                              if (i > 0) const Divider(height: 1),
                              ListTile(
                                onTap: () => _showCode(inv.code, inv.role),
                                title: Text(inv.code,
                                    style: textTheme.labelLarge?.copyWith(
                                      fontFamily: FontFamily.robotoMono.family,
                                      letterSpacing: 2,
                                    )),
                                subtitle: Text(
                                    '${inv.role.label(context)} · ${l10n.inviteExpires(inv.expiresAt)}'
                                    ' ${DateFormat.jm(locale).format(inv.expiresAt)}'),
                                trailing: const Icon(Icons.share_outlined),
                              ),
                            ],
                          ]),
                        ),
                      ],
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
