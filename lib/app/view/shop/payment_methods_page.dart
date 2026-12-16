import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/shop/payment_method_model.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/shop/payment_methods_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/form_fields.dart';
import 'widgets/shop_labels.dart';

/// Payment methods: on/off, and which account each one's money lands in.
class PaymentMethodsPage extends BaseStatefulPage {
  const PaymentMethodsPage({super.key});

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) => PaymentMethodsViewModel(companyId: companyId),
          child: const PaymentMethodsPage(),
        ),
      ),
    );
  }

  @override
  State<PaymentMethodsPage> createState() => _PaymentMethodsPageState();
}

class _PaymentMethodsPageState extends BaseStatefulState<PaymentMethodsPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PaymentMethodsViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.paymentMethodsTitle));

  @override
  Widget body() {
    _urgentErrorObservable = context.select<PaymentMethodsViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<PaymentMethodsViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<PaymentMethodsViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<PaymentMethodsViewModel>();
    final state = vm.state;
    final canEdit = context.select<CompanyViewModel, bool>((c) => c.state.can(Permission.menu));
    final textTheme = Theme.of(context).textTheme;

    Widget tile(PaymentMethodModel m) {
      final busy = state.savingId == m.id;
      final editable = canEdit && !busy;
      return Padding(
        padding: EdgeInsets.all(AppSizer.sp12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(m.kind.icon, color: m.isActive ? CustomColors.iconPrimary : CustomColors.textDisabled),
              SizedBox(width: AppSizer.sp12),
              Expanded(child: Text(m.kind.label(context), style: textTheme.labelLarge)),
              if (busy)
                SizedBox.square(dimension: AppSizer.sp20, child: const CircularProgressIndicator(strokeWidth: 2))
              else
                Switch(
                  value: m.isActive,
                  activeThumbColor: CustomColors.actionPrimaryDefault,
                  // Cash always stays on: the drawer is where change comes from.
                  onChanged: editable && m.kind != PaymentKind.cash ? (v) => vm.setActive(m, v) : null,
                ),
            ]),
            if (m.isActive)
              Padding(
                padding: EdgeInsets.only(left: AppSizer.sp36, top: AppSizer.sp4),
                child: Row(children: [
                  Text('${l10n.paymentLandsIn}: ',
                      style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: state.accounts.any((a) => a.id == m.accountId) ? m.accountId : null,
                      underline: const SizedBox.shrink(),
                      style: appFieldTextStyle(context),
                      items: [
                        for (final a in state.accounts)
                          DropdownMenuItem(value: a.id, child: Text(a.name, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: editable ? (id) => id == null ? null : vm.setAccount(m, id) : null,
                    ),
                  ),
                ]),
              ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.all(AppSizer.sp16),
          children: [
            ResponsiveCenter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: AppSizer.sp12),
                    child: Text(l10n.paymentMethodsSubtitle,
                        style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                  ),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (final (i, m) in state.methods.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        tile(m),
                      ],
                    ]),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (state.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
