import '../../model/sales/sales_models.dart';
import '../../repository/sales_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

/// Sales report for one month. Owned by the page.
class SalesReportViewModel extends BaseViewModel {
  SalesReportViewModel({required this.companyId, DateTime? today, SalesRepository? repository})
      : today = Dates.dateOnly(today ?? DateTime.now()),
        _sales = repository ?? SalesRepository() {
    month = DateTime(this.today.year, this.today.month);
  }

  final String companyId;
  final DateTime today;
  final SalesRepository _sales;

  late DateTime month;
  SalesReportModel? report;
  bool isLoading = false;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    final m = month;
    final res = await _sales.salesReport(companyId: companyId, from: m, to: DateTime(m.year, m.month + 1, 0));
    if (m != month) return; // superseded
    isLoading = false;
    if (res.isComplete) {
      report = res.data;
      notifyListeners();
    } else {
      notify(res);
    }
  }

  Future<void> moveMonth(int delta) async {
    final m = DateTime(month.year, month.month + delta);
    if (m.isAfter(DateTime(today.year, today.month))) return;
    month = m;
    await load();
  }
}
