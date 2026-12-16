import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/journal/journal_entry_model.dart';
import '../model/network/my_response.dart';
import '../service/journal_services.dart';
import '../utils/dates.dart';

/// Which entries the journal list shows.
enum JournalFilter { all, draft, posted }

/// Everything the form submits for one entry.
class JournalEntryDraft {
  const JournalEntryDraft({
    this.id,
    required this.date,
    required this.description,
    this.reference = '',
    this.type = EntryType.general,
    required this.lines,
  });

  /// Null for a new entry.
  final String? id;
  final DateTime date;
  final String description;
  final String reference;
  final EntryType type;

  /// Complete lines only (empty rows already removed).
  final List<JournalLineDraft> lines;
}

class JournalRepository {
  JournalRepository({JournalServices? services}) : _services = services ?? JournalServices();

  final JournalServices _services;

  static const int pageSize = 30;

  Future<MyResponse<List<JournalEntryModel>, dynamic>> getEntries({
    required String companyId,
    JournalFilter filter = JournalFilter.all,
    int offset = 0,
  }) async {
    final res = await _services.getEntries(
      companyId: companyId,
      status: switch (filter) {
        JournalFilter.all => null,
        JournalFilter.draft => EntryStatus.draft.toJson(),
        JournalFilter.posted => EntryStatus.posted.toJson(),
      },
      offset: offset,
      limit: pageSize,
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data
          .whereType<Map<String, dynamic>>()
          .map(JournalEntryModel.fromJson)
          .whereType<JournalEntryModel>()
          .toList(),
    );
  }

  Future<MyResponse<JournalEntryModel, dynamic>> getEntry(String id) async {
    final res = await _services.getEntry(id);
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    final entry = data is Map<String, dynamic> ? JournalEntryModel.fromJson(data) : null;
    if (entry == null) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(entry);
  }

  /// Saves (and optionally posts) the entry, then reads it back so the
  /// caller gets the number and account names.
  Future<MyResponse<JournalEntryModel, dynamic>> saveEntry({
    required String companyId,
    required JournalEntryDraft draft,
    required bool post,
  }) async {
    final res = await _services.saveEntry(
      companyId: companyId,
      entryId: draft.id,
      entryDate: Dates.toJson(draft.date),
      description: draft.description.trim(),
      reference: draft.reference.trim(),
      entryType: draft.type.toJson(),
      lines: draft.lines.map((l) => l.toJson()).toList(),
      post: post,
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final id = res.data;
    if (id is! String || id.isEmpty) return MyResponse.error(S.current.errorGeneric);
    return getEntry(id);
  }

  Future<MyResponse<JournalEntryModel, dynamic>> postEntry(String id) async {
    final res = await _services.postEntry(id);
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    return getEntry(id);
  }

  /// Completes with the new reversing entry.
  Future<MyResponse<JournalEntryModel, dynamic>> reverseEntry({
    required String id,
    required DateTime date,
  }) async {
    final res = await _services.reverseEntry(id: id, entryDate: Dates.toJson(date));
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final newId = res.data;
    if (newId is! String || newId.isEmpty) return MyResponse.error(S.current.errorGeneric);
    return getEntry(newId);
  }

  Future<MyResponse<void, dynamic>> deleteDraft(String id) async {
    final res = await _services.deleteDraft(id);
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    if (data is List && data.isEmpty) return MyResponse.error(S.current.errorNoPermission);
    return MyResponse.complete(null);
  }

  /// Rule violations raised by the journal RPCs become localized strings;
  /// anything else keeps the original exception (401/403 detection).
  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'entry_not_balanced' => S.current.errorEntryNotBalanced,
        'entry_needs_two_lines' => S.current.errorEntryNeedsTwoLines,
        'entry_not_draft' || 'entry_posted' => S.current.errorEntryAlreadyPosted,
        'account_inactive' => S.current.errorEntryInactiveAccount,
        'fiscal_year_closed' => S.current.errorFiscalYearClosed,
        'already_reversed' => S.current.errorEntryAlreadyReversed,
        'entry_not_reversible' || 'entry_not_posted' => S.current.errorEntryNotReversible,
        'reversal_before_original' => S.current.errorReversalBeforeOriginal,
        'not_allowed' => S.current.errorNoPermission,
        _ => null,
      };
      if (message != null) return message;
    }
    return error ?? S.current.errorGeneric;
  }
}
