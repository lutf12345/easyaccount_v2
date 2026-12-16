import '../../../l10n/l10n.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/my_response.dart';
import '../../model/report/report_models.dart';
import '../../model/inventory/inventory_models.dart';
import '../../repository/inventory_repository.dart';
import '../../repository/journal_repository.dart';
import '../../repository/report_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';

part 'dashboard_state.dart';

class DashboardViewModel extends BaseViewModel {
  /// [companyId] is resolved lazily from `CompanyViewModel`.
  DashboardViewModel({
    required String? Function() companyId,
    ReportRepository? reportRepository,
    JournalRepository? journalRepository,
    InventoryRepository? inventoryRepository,
    DateTime Function()? clock,
  })  : _companyId = companyId,
        _clock = clock ?? DateTime.now,
        _reports = reportRepository ?? ReportRepository(),
        _journal = journalRepository ?? JournalRepository(),
        _inventory = inventoryRepository ?? InventoryRepository();

  static const int recentCount = 5;

  final String? Function() _companyId;
  final DateTime Function() _clock;
  final ReportRepository _reports;
  final JournalRepository _journal;
  final InventoryRepository _inventory;

  DashboardState _state = const DashboardState();
  DashboardState get state => _state;

  void _updateState(DashboardState newState) {
    _state = newState;
    notifyListeners();
  }

  /// This VM is app-wide, so the page calls this on entry to drop data
  /// left over from a previous visit or user.
  void reset() {
    consumed();
    _updateState(const DashboardState());
  }

  /// Trial balance as at today, today's / yesterday's / this month's
  /// movements and the latest posted entries, in parallel.
  Future<void> load() async {
    final companyId = _companyId();
    if (_state.isLoading) return;
    if (companyId == null) {
      notify(MyResponse.error(S.current.errorGeneric));
      return;
    }
    _updateState(_state.copyWith(isLoading: true));

    final today = Dates.dateOnly(_clock());
    final yesterday = today.subtract(const Duration(days: 1));
    final monthStart = DateTime(today.year, today.month);
    final (tb, todayRes, yesterdayRes, monthRes, recent, items) = await (
      // Before this year's closing entries, so profit shows until next year.
      _reports.getTrialBalance(companyId: companyId, asOf: today, includeClosing: false),
      _reports.getPeriodActivity(companyId: companyId, from: today, to: today),
      _reports.getPeriodActivity(companyId: companyId, from: yesterday, to: yesterday),
      _reports.getPeriodActivity(companyId: companyId, from: monthStart, to: today),
      _journal.getEntries(companyId: companyId, filter: JournalFilter.posted),
      _inventory.getItems(companyId: companyId),
    ).wait;

    final failed = <MyResponse<dynamic, dynamic>>[tb, todayRes, yesterdayRes, monthRes, recent, items]
        .where((r) => !r.isComplete)
        .firstOrNull;
    if (failed == null) {
      _updateState(_state.copyWith(
        isLoading: false,
        trialBalance: tb.data,
        today: todayRes.data,
        yesterday: yesterdayRes.data,
        month: monthRes.data,
        recentEntries: (recent.data ?? const []).take(recentCount).toList(),
        lowStock: [for (final i in items.data ?? const <InventoryItemModel>[]) if (i.isLow) i],
        lastUpdated: _clock(),
      ));
    } else {
      _state = _state.copyWith(isLoading: false); // no notify: notify() below rebuilds once
      notify(failed);
    }
  }
}
