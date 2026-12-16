import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/team/team_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/team/audit_log_view_model.dart';
import '../base_stateful_page.dart';

/// Who cancelled, refunded, changed prices or adjusted stock, newest first.
class AuditLogPage extends BaseStatefulPage {
  const AuditLogPage({super.key});

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => AuditLogViewModel(companyId: companyId),
        child: const AuditLogPage(),
      ),
    ));
  }

  @override
  State<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends BaseStatefulState<AuditLogPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuditLogViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.auditTitle));

  IconData _icon(String action) => switch (action) {
        'sale_voided' || 'sale_refunded' => Icons.point_of_sale,
        'expense_voided' || 'expense_paid' => Icons.receipt_long_outlined,
        'price_changed' ||
        'product_added' ||
        'product_deactivated' =>
          Icons.sell_outlined,
        'stock_waste' ||
        'stock_count' ||
        'stock_opening' =>
          Icons.inventory_2_outlined,
        'entry_reversed' || 'year_closed' => Icons.menu_book_outlined,
        'member_joined' ||
        'role_changed' ||
        'member_removed' =>
          Icons.people_outline,
        _ => Icons.history,
      };

  /// Extra detail in plain words where it helps: amounts, old → new, reason.
  String? _detail(AuditLogModel e) {
    final d = e.details;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String rm(Object? v) => 'RM ${Money.format(Money.fromJson(v), locale)}';
    final parts = <String>[
      if (d['old_price'] != null)
        '${rm(d['old_price'])} → ${rm(d['new_price'])}',
      if (d['total'] != null) rm(d['total']),
      if (d['amount'] != null) rm(d['amount']),
      if (d['value'] != null) rm(d['value']),
      if (d['reason'] is String) d['reason'] as String,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget body() {
    _urgentErrorObservable =
        context.select<AuditLogViewModel, ErrorModel>((vm) => vm.urgentError);
    final response =
        context.select<AuditLogViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<AuditLogViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<AuditLogViewModel>();
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(AppSizer.sp16),
            children: [
              ResponsiveCenter(
                child: vm.entries.isEmpty && !vm.isLoading
                    ? Padding(
                        padding: EdgeInsets.all(AppSizer.sp24),
                        child: Text(l10n.auditEmpty,
                            textAlign: TextAlign.center,
                            style: textTheme.labelMedium
                                ?.copyWith(color: CustomColors.textSecondary)),
                      )
                    : Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final (i, e) in vm.entries.indexed) ...[
                            if (i > 0) const Divider(height: 1),
                            ListTile(
                              leading: Icon(_icon(e.action),
                                  color: CustomColors.iconPrimary),
                              title: Text(
                                '${l10n.auditAction(e.action)}: ${e.summary}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: AppSizer.sp18,
                                      fontWeight: FontWeight.w700,
                                      color: CustomColors.textDefault,
                                    ),
                              ),
                              subtitle: Text(
                                [
                                  if (_detail(e) case final d?) d,
                                  DateFormat.yMMMd(locale)
                                      .add_jm()
                                      .format(e.at),
                                  if (e.actorEmail case final who?)
                                    l10n.auditBy(
                                      who,
                                    ),
                                ].join('\n'),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontSize: AppSizer.sp14,
                                      fontWeight: FontWeight.w400,
                                      color: CustomColors.textSecondary,
                                    ),
                              ),
                              isThreeLine: _detail(e) != null,
                            ),
                          ],
                        ]),
                      ),
              ),
            ],
          ),
        ),
        if (vm.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
