import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/inventory/inventory_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/inventory/stock_count_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/form_fields.dart';
import 'widgets/inventory_widgets.dart';

/// Count stock: enter what is on the shelf; the difference from the records
/// (in units and RM at average cost) shows before saving.
class StockCountPage extends BaseStatefulPage {
  const StockCountPage({super.key});

  static Future<bool?> open(BuildContext context) {
    final companyId = context.read<CompanyViewModel>().state.company?.id;
    if (companyId == null) return Future.value(false);
    return Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => StockCountViewModel(companyId: companyId),
        child: const StockCountPage(),
      ),
    ));
  }

  @override
  State<StockCountPage> createState() => _StockCountPageState();
}

class _StockCountPageState extends BaseStatefulState<StockCountPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<StockCountViewModel>().load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.actionStockCount));

  Future<void> _save() async {
    final vm = context.read<StockCountViewModel>();
    final res = await vm.save();
    if (!mounted || !res.isComplete) return;
    vm.consumed();
    showSnackBarMessage(context.l10n.countSaved);
    Navigator.of(context).pop(true);
  }

  String _signedRm(int cents) => '${cents > 0 ? '+' : ''}${rmOf(context, cents)}';

  @override
  Widget body() {
    _urgentErrorObservable = context.select<StockCountViewModel, ErrorModel>((vm) => vm.urgentError);
    final response = context.select<StockCountViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<StockCountViewModel>().consumed();
    });

    final l10n = context.l10n;
    final vm = context.watch<StockCountViewModel>();
    final textTheme = Theme.of(context).textTheme;

    Widget row(InventoryItemModel item) {
      final diff = vm.difference(item);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSizer.sp12, vertical: AppSizer.sp8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name, style: textTheme.labelLarge),
              Text(l10n.onRecordLabel(qtyWithUnit(context, item.qtyOnHand, item.unit)),
                  style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary)),
              if (diff != null && diff != 0)
                Text(
                  l10n.countDifference(
                      '${diff > 0 ? '+' : ''}${qtyWithUnit(context, diff, item.unit)} (${_signedRm(vm.differenceValue(item))})'),
                  style: textTheme.labelSmall?.copyWith(color: diff < 0 ? CustomColors.textCritcal : CustomColors.textSuccess),
                ),
            ]),
          ),
          SizedBox(
            width: AppSizer.sp130,
            child: QtyField(
              label: '',
              unit: item.unit,
              onChanged: (q) => vm.setCounted(item, q),
              marginBottom: 0,
            ),
          ),
        ]),
      );
    }

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.all(AppSizer.sp16),
          children: [
            ResponsiveCenter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.countHint, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
                SizedBox(height: AppSizer.sp12),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    for (final (i, item) in vm.items.indexed) ...[if (i > 0) const Divider(height: 1), row(item)],
                  ]),
                ),
                if (vm.counted.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSizer.sp12),
                    child: Text(l10n.countDifference(_signedRm(vm.totalDifferenceValue)),
                        style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                PrimaryButton(
                  label: l10n.actionSave,
                  isBusy: vm.isSaving,
                  onPressed: vm.counted.isEmpty || vm.isSaving ? null : _save,
                ),
              ]),
            ),
          ],
        ),
        if (vm.isLoading) buildLoadingIndicator(),
      ],
    );
  }
}
