part of 'journal_view_model.dart';

class JournalState {
  static const Object _sentinel = Object();

  const JournalState({
    this.entries = const [],
    this.filter = JournalFilter.all,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.hasLoaded = false,
    this.busyEntryId,
  });

  /// Newest first, as returned by the server, plus local inserts.
  final List<JournalEntryModel> entries;
  final JournalFilter filter;
  final bool isLoading;
  final bool isLoadingMore;

  /// The last page was full, so there may be more on the server.
  final bool hasMore;
  final bool hasLoaded;

  /// Entry being posted, reversed or deleted (its card shows a spinner).
  final String? busyEntryId;

  bool get isBusy => busyEntryId != null;

  JournalState copyWith({
    List<JournalEntryModel>? entries,
    JournalFilter? filter,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    bool? hasLoaded,
    Object? busyEntryId = _sentinel,
  }) =>
      JournalState(
        entries: entries ?? this.entries,
        filter: filter ?? this.filter,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        hasMore: hasMore ?? this.hasMore,
        hasLoaded: hasLoaded ?? this.hasLoaded,
        busyEntryId: identical(busyEntryId, _sentinel) ? this.busyEntryId : busyEntryId as String?,
      );
}
