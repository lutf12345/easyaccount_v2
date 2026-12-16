import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../model/sales/sales_models.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/sales/sales_report_view_model.dart';
import '../base_stateful_page.dart';
import '../expense/widgets/spend_widgets.dart' show MonthSwitcher;
import '../shop/widgets/shop_labels.dart';
import '../reports/widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';

/// One month of sales: totals, best sellers, busy days and hours, and how
/// customers paid.
class SalesReportPage extends BaseStatefulPage {
  const SalesReportPage({super.key});

  static Future<void> open(BuildContext context) async {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => SalesReportViewModel(companyId: companyId),
        child: const SalesReportPage(),
      ),
    ));
  }

  @override
  State<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends BaseStatefulState<SalesReportPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SalesReportViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.salesReportTitle),
        actions: [
          Consumer<SalesReportViewModel>(builder: (context, vm, _) {
            final r = vm.report;
            final period = DateFormat.yMMMM(Localizations.localeOf(context).toLanguageTag()).format(vm.month);
            return ExportPdfButton(
              fileName: pdfFileName(context.l10n.salesReportTitle, vm.month),
              build: r == null || vm.isLoading
                  ? null
                  : (pdf) => pdf.salesReport(r, period: period, paymentLabel: (p) => p.kind?.label(context) ?? p.name),
            );
          }),
        ],
      );

  @override
  Widget body() {
    _urgentErrorObservable = context.select<SalesReportViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<SalesReportViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<SalesReportViewModel>().consumed();
    });

    final vm = context.watch<SalesReportViewModel>();
    final r = vm.report;
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(AppSizer.sp16),
            children: [
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MonthSwitcher(month: vm.month, today: vm.today, onMove: vm.moveMonth),
                    if (r != null) ..._report(r),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (vm.isLoading) buildLoadingIndicator(),
      ],
    );
  }

  List<Widget> _report(SalesReportModel r) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String rm(int c) => 'RM ${Money.format(c, locale)}';
    final mono = textTheme.labelLarge?.copyWith(fontFamily: FontFamily.robotoMono.family);

    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
          child: Row(children: [
            Expanded(child: Text(label, style: textTheme.labelMedium?.copyWith(fontWeight: bold ? FontWeight.w700 : null))),
            Text(value, style: mono?.copyWith(fontWeight: bold ? FontWeight.w700 : null)),
          ]),
        );

    Widget card(String title, List<Widget> children) => Card(
          child: Padding(
            padding: EdgeInsets.all(AppSizer.sp16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              SizedBox(height: AppSizer.sp8),
              ...children,
            ]),
          ),
        );

    Widget bar(String label, String value, double share) => Padding(
          padding: EdgeInsets.only(bottom: AppSizer.sp8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(label, style: textTheme.labelMedium)),
              Text(value, style: textTheme.labelMedium?.copyWith(fontFamily: FontFamily.robotoMono.family)),
            ]),
            SizedBox(height: AppSizer.sp4),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSizer.sp4),
              child: LinearProgressIndicator(
                value: share.clamp(0, 1),
                minHeight: AppSizer.sp6,
                color: CustomColors.actionPrimaryDefault,
                backgroundColor: CustomColors.surfaceHovered,
              ),
            ),
          ]),
        );

    if (r.count == 0) {
      return [
        Padding(
          padding: EdgeInsets.all(AppSizer.sp24),
          child: Text(l10n.rpNoSales,
              textAlign: TextAlign.center, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
        ),
      ];
    }
    final topQty = r.byProduct.isEmpty ? 1 : r.byProduct.first.qty;
    final topDay = r.byDay.fold(1, (m, d) => d.net > m ? d.net : m);
    final topHour = r.byHour.fold(1, (m, h) => h.count > m ? h.count : m);
    final paid = r.byPayment.fold(0, (s, p) => s + p.amount);

    return [
      card(l10n.salesReportTitle, [
        row(l10n.rpSalesCount, '${r.count}'),
        row(l10n.subtotalLabel, rm(r.gross)),
        if (r.discounts > 0) row(l10n.discountLabel, rm(-r.discounts)),
        row(l10n.rpNetSales, rm(r.net)),
        if (r.refunds > 0) row(l10n.rpRefunds, rm(-r.refunds)),
        const Divider(),
        row(l10n.rpKept, rm(r.kept), bold: true),
        row(l10n.rpAverage, rm(r.average)),
      ]),
      card(l10n.rpBestSellers, [
        for (final p in r.byProduct) bar(p.name, '${l10n.rpQty(p.qty)} · ${rm(p.amount)}', p.qty / topQty),
      ]),
      card(l10n.rpByPayment, [
        for (final p in r.byPayment)
          bar(p.kind?.label(context) ?? p.name, rm(p.amount), paid == 0 ? 0 : p.amount / paid),
      ]),
      card(l10n.rpByDay, [
        for (final d in r.byDay) bar(DateFormat.MMMEd(locale).format(d.date), '${d.count} · ${rm(d.net)}', d.net / topDay),
      ]),
      card(l10n.rpByHour, [
        for (final h in r.byHour)
          bar(DateFormat.j(locale).format(DateTime(2000, 1, 1, h.hour)), '${h.count}', h.count / topHour),
      ]),
    ];
  }
}
