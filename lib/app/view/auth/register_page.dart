import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/my_response.dart';
import '../../repository/auth_repository.dart';
import '../../utils/app_sizer.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import '../widgets/alert_dialog.dart';

class RegisterPage extends BaseStatefulPage {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends BaseStatefulState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.registerTitle));

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<AuthViewModel>().register(
          fullName: _name.text,
          email: _email.text,
          password: _password.text,
        );
  }

  Future<void> _onRegistered(SignUpResult? result) async {
    if (result == SignUpResult.confirmEmail) {
      final l10n = context.l10n;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AppAlertDialog(
          title: l10n.checkEmailTitle,
          description: l10n.checkEmailMessage(_email.text.trim()),
          showCancelButton: false,
          confirmButtonText: l10n.actionOk,
          onConfirmPressed: () => Navigator.of(dialogContext).pop(),
        ),
      );
    }
    if (!mounted) return;
    // Back to the root: AuthGate shows login, or the company flow if signed in.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget body() {
    final response = context.select<AuthViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final vm = context.read<AuthViewModel>();
      if (response.status == ResponseStatus.ERROR) {
        showErrorAlertDialog<void>(response: response);
        vm.consumed();
      } else if (response.status == ResponseStatus.COMPLETE) {
        vm.consumed();
        final data = response.data;
        _onRegistered(data is SignUpResult ? data : null);
      }
    });

    final isBusy = context.select<AuthViewModel, bool>((vm) => vm.isSubmitting);
    final l10n = context.l10n;
    return AuthCard(
      title: l10n.registerTitle,
      subtitle: l10n.registerSubtitle,
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomTextFormField(
                l10n.fullNameLabel,
                isRequired: true,
                controller: _name,
                focusNode: _nameFocus,
                nextFocusNode: _emailFocus,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                validator: Validators.required(context),
              ),
              CustomTextFormField(
                l10n.emailLabel,
                isRequired: true,
                controller: _email,
                focusNode: _emailFocus,
                nextFocusNode: _passwordFocus,
                keyboardType: TextInputType.emailAddress,
                autoCorrect: false,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: Validators.email(context),
              ),
              CustomTextFormField(
                l10n.passwordLabel,
                isRequired: true,
                controller: _password,
                focusNode: _passwordFocus,
                nextFocusNode: _confirmFocus,
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                obscureText: _obscure,
                autoCorrect: false,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                validator: Validators.password(context),
              ),
              CustomTextFormField(
                l10n.confirmPasswordLabel,
                isRequired: true,
                controller: _confirm,
                focusNode: _confirmFocus,
                obscureText: _obscure,
                autoCorrect: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                validator: (v) => v != _password.text ? l10n.validationPasswordMatch : null,
                marginBottom: AppSizer.sp24,
              ),
              PrimaryButton(label: l10n.actionRegister, isBusy: isBusy, onPressed: _submit),
              SizedBox(height: AppSizer.sp12),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l10n.haveAccountPrompt),
                  TextButton(
                    onPressed: isBusy ? null : () => Navigator.of(context).maybePop(),
                    child: Text(l10n.actionLogin),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
