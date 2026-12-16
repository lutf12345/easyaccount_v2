import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/role_labels.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// The signed-in user, their company and role, language, and log out.
class ProfilePage extends BaseStatefulPage {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends BaseStatefulState<ProfilePage> {
  @override
  PreferredSizeWidget? appbar() =>
      AppBar(title: Text(context.l10n.profileTitle));

  @override
  Widget body() {
    final l10n = context.l10n;
    final auth = context.read<AuthViewModel>();
    final state = context.watch<CompanyViewModel>().state;
    final company = state.company;
    final isLoggingOut =
        context.select<AuthViewModel, bool>((vm) => vm.isLoggingOut);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context);

    return ListView(
      padding: EdgeInsets.all(AppSizer.sp16),
      children: [
        ResponsiveCenter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: Text(
                        auth.fullName ?? auth.email ?? l10n.anonymousUser,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: CustomColors.textDefault,
                          fontSize: AppSizer.sp20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: auth.fullName != null
                          ? Text(
                              auth.email ?? '',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: CustomColors.textSecondary,
                                fontSize: AppSizer.sp14,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : null,
                    ),
                    if (company != null) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.business_outlined),
                        title: Text(
                          company.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: CustomColors.textDefault,
                            fontSize: AppSizer.sp20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (company.registrationNo != null)
                              company.registrationNo,
                            '${l10n.fiscalYearStartLabel}: '
                                '${DateFormat.MMMM(locale).format(DateTime(2000, company.fiscalYearStartMonth))}',
                          ].join('\n'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: CustomColors.textSecondary,
                            fontSize: AppSizer.sp14,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        isThreeLine: company.registrationNo != null,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: Text(
                          l10n.roleLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: CustomColors.textDefault,
                            fontSize: AppSizer.sp16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: Text(
                          _roleLabel(context, state.role),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: CustomColors.textPrimary,
                            fontSize: AppSizer.sp16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: AppSizer.sp16),
              Card(
                child: ValueListenableBuilder<Locale?>(
                  valueListenable: localeController,
                  builder: (context, chosen, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                            AppSizer.sp16, AppSizer.sp12, AppSizer.sp16, 0),
                        child: Text(l10n.languageLabel,
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                )),
                      ),
                      Padding(
                        padding: EdgeInsets.all(AppSizer.sp16),
                        child: ShadRadioGroup<String>(
                          initialValue:
                              chosen?.languageCode ?? _systemLanguage,
                          spacing: AppSizer.sp16,
                          onChanged: (v) => localeController.value =
                              v == null || v == _systemLanguage
                                  ? null
                                  : Locale(v),
                          items: [
                            for (final (value, label) in [
                              (_systemLanguage, l10n.languageSystem),
                              ('en', l10n.languageEnglish),
                              ('ms', l10n.languageMalay),
                            ])
                              ShadRadio<String>(
                                value: value,
                                label: Text(
                                  label,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: CustomColors.textDefault,
                                    fontSize: AppSizer.sp16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: AppSizer.sp24),
              // Logging out an anonymous dev user would orphan its company.
              if (auth.skipLogin)
                Text(
                  l10n.skipLoginNotice,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: CustomColors.textWarning),
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CustomColors.actionCriticalDefault,
                    side: const BorderSide(color: CustomColors.borderCritical),
                    minimumSize: Size.fromHeight(AppSizer.sp48),
                  ),
                  onPressed: isLoggingOut
                      ? null
                      : () => context.read<AuthViewModel>().logout(),
                  icon: const Icon(Icons.logout),
                  label: Text(l10n.actionLogout),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Radio value for "follow the device language" (`localeController` = null).
const String _systemLanguage = 'system';

String _roleLabel(BuildContext context, MemberRole role) => role.label(context);
