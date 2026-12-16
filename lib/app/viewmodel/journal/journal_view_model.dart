import '../../../l10n/l10n.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/journal_repository.dart';
import '../base_view_model.dart';

part 'journal_state.dart';

/// The general journal list: filter, paging, and post / reverse / delete.
/// Creating and editing happen in `JournalEntryFormViewModel`.
class JournalViewModel extends BaseViewModel {
  /// [companyId] is resolved lazily from `CompanyViewModel`.
  JournalViewModel({required String? Function() companyId, JournalRepository? repository})
      : _companyId = companyId,
        _repository = repository ?? JournalRepository();

  final String? Function() _companyId;
  final JournalRepository _repository;

  JournalState _state = const JournalState();
  JournalState get state => _state;

  void _updateState(JournalState newState) {
    _state = newState;
    notifyListeners();
  }

  void reset() {
    consumed();
    _updateState(const JournalState());
  }

  Future<void> setFilter(JournalFilter filter) async {
    if (filter == _state.filter) return;
    _updateState(_state.copyWith(filter: filter, entries: const [], hasLoaded: false));
    await load();
  }

  /// First page (also used for pull-to-refresh).
  Future<void> load() async {
    final companyId = _companyId();
    if (_state.isLoading) return;
    if (companyId == null) {
      notify(MyResponse.error(S.current.errorGeneric));
      return;
    }
    _updateState(_state.copyWith(isLoading: true));

    final filter = _state.filter;
    final res = await _repository.getEntries(companyId: companyId, filter: filter);
    if (filter != _state.filter) return; // the filter changed while loading

    final entries = res.data;
    if (res.isComplete && entries != null) {
      _updateState(_state.copyWith(
        isLoading: false,
        hasLoaded: true,
        entries: entries,
        hasMore: entries.length >= JournalRepository.pageSize,
      ));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(res);
    }
  }

  Future<void> loadMore() async {
    final companyId = _companyId();
    if (companyId == null || !_state.hasMore || _state.isLoading || _state.isLoadingMore) return;
    _updateState(_state.copyWith(isLoadingMore: true));

    final filter = _state.filter;
    final res = await _repository.getEntries(
      companyId: companyId,
      filter: filter,
      offset: _state.entries.length,
    );
    if (filter != _state.filter) return;

    final more = res.data;
    if (res.isComplete && more != null) {
      final known = {for (final e in _state.entries) e.id};
      _updateState(_state.copyWith(
        isLoadingMore: false,
        entries: [..._state.entries, ...more.where((e) => !known.contains(e.id))],
        hasMore: more.length >= JournalRepository.pageSize,
      ));
    } else {
      _state = _state.copyWith(isLoadingMore: false);
      notify(res);
    }
  }

  /// Puts a saved entry into the list (replacing its old version), or drops
  /// it when it no longer matches the filter.
  void upsert(JournalEntryModel entry) {
    final matches = switch (_state.filter) {
      JournalFilter.all => true,
      JournalFilter.draft => entry.isDraft,
      JournalFilter.posted => !entry.isDraft,
    };
    final others = _state.entries.where((e) => e.id != entry.id).toList();
    _updateState(_state.copyWith(entries: matches ? _sorted([entry, ...others]) : others));
  }

  /// Returns the posted entry, or null on failure (already reported).
  Future<JournalEntryModel?> post(JournalEntryModel entry) async {
    final res = await _run(entry, () => _repository.postEntry(entry.id));
    final posted = res?.data;
    if (posted != null) upsert(posted);
    return posted;
  }

  /// Posts the reversal on [date]. Returns the reversing entry.
  Future<JournalEntryModel?> reverse(JournalEntryModel entry, DateTime date) async {
    final res = await _run(entry, () => _repository.reverseEntry(id: entry.id, date: date));
    final reversal = res?.data;
    if (reversal == null) return null;
    // Mark the original as reversed without refetching it.
    _state = _state.copyWith(entries: [
      for (final e in _state.entries) e.id == entry.id ? e.copyWith(reversedByNo: reversal.entryNo) : e,
    ]);
    upsert(reversal);
    return reversal;
  }

  Future<bool> deleteDraft(JournalEntryModel entry) async {
    final res = await _run(entry, () => _repository.deleteDraft(entry.id));
    if (res == null || !res.isComplete) return false;
    _updateState(_state.copyWith(entries: _state.entries.where((e) => e.id != entry.id).toList()));
    return true;
  }

  /// Marks [entry] busy while [action] runs. Publishes a failure through
  /// [notify]. Returns null when another action is already running.
  Future<MyResponse<T, dynamic>?> _run<T>(
    JournalEntryModel entry,
    Future<MyResponse<T, dynamic>> Function() action,
  ) async {
    if (_state.isBusy) return null;
    _updateState(_state.copyWith(busyEntryId: entry.id));

    final res = await action();

    _state = _state.copyWith(busyEntryId: null);
    if (res.isComplete) {
      notifyListeners();
    } else {
      notify(res);
    }
    return res;
  }

  static List<JournalEntryModel> _sorted(List<JournalEntryModel> entries) => entries
    ..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      // Drafts (no number) first, then higher numbers first.
      final an = a.entryNo, bn = b.entryNo;
      if (an == null || bn == null) return an == null ? (bn == null ? 0 : -1) : 1;
      return bn.compareTo(an);
    });
}
