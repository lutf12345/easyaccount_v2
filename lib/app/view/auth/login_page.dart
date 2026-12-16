import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/utils/constant.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/custom_text_form_field.dart';
import '../widgets/form_fields.dart';
import 'register_page.dart';

class LoginPage extends BaseStatefulPage {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends BaseStatefulState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context
        .read<AuthViewModel>()
        .login(email: _email.text, password: _password.text);
  }

  @override
  Widget body() {
    final response =
        context.select<AuthViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // The register page shares this VM; only the route on top reacts.
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final vm = context.read<AuthViewModel>();
      if (response.status == ResponseStatus.ERROR) {
        showErrorAlertDialog<void>(response: response);
        vm.consumed();
      } else if (response.status == ResponseStatus.COMPLETE) {
        vm.consumed(); // AuthGate switches to the company flow
      }
    });

    final isBusy = context.select<AuthViewModel, bool>((vm) => vm.isSubmitting);
    final l10n = context.l10n;

    return AuthCard(
      title: l10n.loginTitle,
      subtitle: l10n.loginSubtitle,
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomTextFormField(
                l10n.emailLabel,
                isRequired: false,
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
                isRequired: false,
                controller: _password,
                focusNode: _passwordFocus,
                suffixIcon: IconButton(
                  icon: Icon(_obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                obscureText: _obscure,
                autoCorrect: false,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                validator: Validators.required(context),
                marginBottom: AppSizer.sp24,
              ),
              PrimaryButton(
                  label: l10n.actionLogin, isBusy: isBusy, onPressed: _submit),
              SizedBox(height: AppSizer.sp12),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l10n.noAccountPrompt),
                  TextButton(
                    onPressed: isBusy
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => const RegisterPage()),
                            ),
                    child: Text(
                      l10n.actionSignUp,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: CustomColors.primaryColor,
                          ),
                    ),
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
