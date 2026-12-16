import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/shop/payment_method_model.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/shop/onboarding_view_model.dart';
import '../base_stateful_page.dart';
import '../reports/widgets/report_widgets.dart';
import '../widgets/form_fields.dart';
import '../widgets/money_field.dart';
import 'widgets/shop_labels.dart';

/// Shop setup after creating the company, one plain question per step:
/// how customers pay, money on hand, things owned, debts. Finishing posts
/// the opening balances against Capital.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final company = context.read<CompanyViewModel>();
    return ChangeNotifierProvider(
      create: (_) => OnboardingViewModel(
        companyId: company.state.company?.id ?? '',
        onFinished: company.load,
      ),
      child: const OnboardingView(),
    );
  }
}

/// The steps themselves; reads [OnboardingViewModel] from above.
class OnboardingView extends BaseStatefulPage {
  const OnboardingView({super.key});

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends BaseStatefulState<OnboardingView> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OnboardingViewModel>().start();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.onboardingTitle),
        actions: [
          if (!context.read<AuthViewModel>().skipLogin)
            TextButton(
              onPressed: () => context.read<AuthViewModel>().logout(),
              child: Text(context.l10n.actionLogout, style: const TextStyle(color: Colors.white)),
            ),
        ],
      );

  @override
  Widget body() {
    _urgentErrorObservable = context.select<OnboardingViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<OnboardingViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<OnboardingViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<OnboardingViewModel>();
    final state = vm.state;
    if (state.isLoading) return const Center(child: CircularProgressIndicator());

    final (title, hint, content) = switch (state.step) {
      0 => (l10n.onboardingPaymentsTitle, l10n.onboardingPaymentsHint, _payments(vm)),
      1 => (l10n.onboardingMoneyTitle, l10n.onboardingMoneyHint, _amounts(vm, OpeningGroup.money)),
      2 => (l10n.onboardingOwnedTitle, l10n.onboardingOwnedHint, _amounts(vm, OpeningGroup.owned)),
      _ => (l10n.onboardingOwedTitle, l10n.onboardingOwedHint, _owedAndSummary(vm)),
    };
    final isLast = state.step == OnboardingViewModel.stepCount - 1;

    return AuthCard(
      title: title,
      subtitle: hint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(
            value: (state.step + 1) / OnboardingViewModel.stepCount,
            color: CustomColors.actionPrimaryDefault,
            backgroundColor: CustomColors.surfaceHovered,
          ),
          Padding(
            padding: EdgeInsets.only(top: AppSizer.sp4, bottom: AppSizer.sp16),
            child: Text(
              l10n.onboardingStepOf(state.step + 1, OnboardingViewModel.stepCount),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
            ),
          ),
          // A fresh subtree per step, so each step's fields start from state.
          KeyedSubtree(key: ValueKey(state.step), child: content),
          SizedBox(height: AppSizer.sp16),
          Row(
            children: [
              if (state.step > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: state.isSaving ? null : vm.back,
                    child: Text(l10n.actionBack),
                  ),
                ),
              if (state.step > 0) SizedBox(width: AppSizer.sp12),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: isLast ? l10n.actionFinishSetup : l10n.actionNext,
                  isBusy: state.isSaving,
                  onPressed: isLast ? vm.finish : vm.next,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _payments(OnboardingViewModel vm) => Column(
        children: [
          for (final kind in PaymentKind.values)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: vm.state.paymentKinds.contains(kind),
              onChanged: kind == PaymentKind.cash ? null : (_) => vm.togglePayment(kind),
              secondary: Icon(kind.icon, color: CustomColors.iconPrimary),
              title: Text(kind.label(context)),
              activeColor: CustomColors.actionPrimaryDefault,
            ),
        ],
      );

  String _fieldLabel(OpeningField f) {
    final l10n = context.l10n;
    return switch (f) {
      OpeningField.cashDrawer => l10n.openingCashDrawer,
      OpeningField.bank => l10n.openingBank,
      OpeningField.kitchenEquipment => l10n.openingKitchen,
      OpeningField.furniture => l10n.openingFurniture,
      OpeningField.vehicles => l10n.openingVehicles,
      OpeningField.posHardware => l10n.openingPos,
      OpeningField.renovation => l10n.openingRenovation,
      OpeningField.suppliers => l10n.openingSuppliers,
      OpeningField.shortTermLoan => l10n.openingShortLoan,
      OpeningField.bankLoan => l10n.openingBankLoan,
    };
  }

  Widget _amounts(OnboardingViewModel vm, OpeningGroup group) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final f in vm.state.fields(group))
            MoneyField(
              key: ValueKey(f),
              label: _fieldLabel(f),
              initialCents: vm.state.amountOf(f),
              enabled: !vm.state.isSaving,
              onChanged: (c) => vm.setAmount(f, c),
            ),
        ],
      );

  Widget _owedAndSummary(OnboardingViewModel vm) {
    final l10n = context.l10n;
    final state = vm.state;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    Widget line(String label, int cents, {bool bold = false}) => Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp4),
          child: Row(children: [
            Expanded(child: Text(label, style: textTheme.labelMedium?.copyWith(fontWeight: bold ? FontWeight.w700 : null))),
            Text(
              'RM ${Money.format(cents, locale)}',
              style: textTheme.labelLarge?.copyWith(
                fontFamily: FontFamily.robotoMono.family,
                fontWeight: bold ? FontWeight.w700 : null,
                color: cents < 0 ? CustomColors.textCritcal : null,
              ),
            ),
          ]),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _amounts(vm, OpeningGroup.owed),
        DateField(
          label: l10n.onboardingDateLabel,
          value: state.openingDate,
          onChanged: vm.setOpeningDate,
        ),
        SizedBox(height: AppSizer.sp16),
        Container(
          padding: EdgeInsets.all(AppSizer.sp12),
          decoration: BoxDecoration(
            color: CustomColors.surfacePrimarySubdued,
            borderRadius: BorderRadius.circular(AppSizer.sp8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.onboardingSummaryTitle, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              SizedBox(height: AppSizer.sp8),
              line(l10n.onboardingHas, state.money + state.owned),
              line(l10n.onboardingOwes, state.owed),
              const Divider(),
              line(l10n.onboardingCapital, state.capital, bold: true),
              if (state.capital < 0)
                Text(l10n.onboardingCapitalNegative,
                    style: textTheme.labelSmall?.copyWith(color: CustomColors.textCritcal)),
            ],
          ),
        ),
      ],
    );
  }
}
