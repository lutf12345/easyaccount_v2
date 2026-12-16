import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../viewmodel/admin/account_view_model.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';

/// First sign-in: create the company (the user becomes its owner).
class CompanySetupPage extends BaseStatefulPage {
  const CompanySetupPage({super.key});

  @override
  State<CompanySetupPage> createState() => _CompanySetupPageState();
}

class _CompanySetupPageState extends BaseStatefulState<CompanySetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _regNo = TextEditingController();
  final _nameFocus = FocusNode();
  final _regNoFocus = FocusNode();
  final _joinKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  int _startMonth = 1;
  ErrorModel? _urgentErrorObservable;

  @override
  void dispose() {
    _name.dispose();
    _regNo.dispose();
    _nameFocus.dispose();
    _regNoFocus.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.companySetupTitle),
        actions: [
          // An admin without a shop of their own can go back to the admin menu.
          if (context.read<AccountViewModel>().isAdmin)
            IconButton(
              tooltip: context.l10n.adminMenuTitle,
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () => context.read<AccountViewModel>().backToAdminMenu(),
            ),
          if (!context.read<AuthViewModel>().skipLogin)
            TextButton(
              onPressed: () => context.read<AuthViewModel>().logout(),
              child: Text(
                context.l10n.actionLogout,
                style: const TextStyle(color: Colors.white),
              ),
            ),
        ],
      );

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<CompanyViewModel>().create(
          name: _name.text,
          registrationNo: _regNo.text,
          fiscalYearStartMonth: _startMonth,
        );
  }

  void _join() {
    if (!(_joinKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<CompanyViewModel>().join(_code.text);
  }

  @override
  Widget body() {
    _urgentErrorObservable = context.select<CompanyViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<CompanyViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<CompanyViewModel>().consumed();
    });

    final isBusy = context.select<CompanyViewModel, bool>((vm) => vm.state.isSaving || vm.state.isLoading);
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();

    return AuthCard(
      title: l10n.companySetupTitle,
      subtitle: l10n.companySetupSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Form(
            key: _joinKey,
            child: Container(
              padding: EdgeInsets.all(AppSizer.sp12),
              decoration: BoxDecoration(
                color: CustomColors.surfacePrimarySubdued,
                borderRadius: BorderRadius.circular(AppSizer.sp8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.joinShopTitle,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  Text(l10n.joinShopHint, style: Theme.of(context).textTheme.labelMedium),
                  SizedBox(height: AppSizer.sp8),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: CustomTextFormField(
                        '',
                        controller: _code,
                        hintText: l10n.inviteCodeLabel,
                        autoCorrect: false,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 8,
                        validator: (v) => (v ?? '').trim().length != 8 ? l10n.errorInvalidInvite : null,
                        marginBottom: 0,
                      ),
                    ),
                    SizedBox(width: AppSizer.sp8),
                    Padding(
                      padding: EdgeInsets.only(top: AppSizer.sp4),
                      child: FilledButton(onPressed: isBusy ? null : _join, child: Text(l10n.actionJoin)),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSizer.sp16),
            child: Text(l10n.orCreateShop, style: Theme.of(context).textTheme.labelLarge),
          ),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomTextFormField(
                  l10n.companyNameLabel,
                  isRequired: true,
                  controller: _name,
                  focusNode: _nameFocus,
                  nextFocusNode: _regNoFocus,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 200,
                  validator: Validators.required(context),
                ),
                CustomTextFormField(
                  l10n.registrationNoLabel,
                  showOptional: true,
                  controller: _regNo,
                  focusNode: _regNoFocus,
                  autoCorrect: false,
                  textInputAction: TextInputAction.done,
                  maxLength: 50,
                ),
                LabeledField(
                  l10n.fiscalYearStartLabel,
                  isRequired: true,
                  marginBottom: AppSizer.sp24,
                  child: DropdownButtonFormField<int>(
                    initialValue: _startMonth,
                    decoration: appInputDecoration(),
                    style: appFieldTextStyle(context),
                    items: [
                      for (var m = 1; m <= 12; m++)
                        DropdownMenuItem(
                          value: m,
                          child: Text(DateFormat.MMMM(locale).format(DateTime(2000, m))),
                        ),
                    ],
                    onChanged: isBusy ? null : (m) => setState(() => _startMonth = m ?? 1),
                  ),
                ),
                PrimaryButton(label: l10n.actionCreateCompany, isBusy: isBusy, onPressed: _submit),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
