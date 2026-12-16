import '../model/network/my_response.dart';
import 'base_services.dart';

class JournalServices extends BaseServices {
  JournalServices({super.client});

  static const String _entries = 'journal_entries';

  /// Entry columns, computed reversal numbers, and lines with their account.
  static const String _select =
      '*, reversed_by_no, reversal_of_no, journal_lines(*, accounts(code, name))';

  /// Newest first; drafts (no number yet) before posted entries of the same day.
  Future<MyResponse<dynamic, dynamic>> getEntries({
    required String companyId,
    String? status,
    required int offset,
    required int limit,
  }) =>
      callAPI((client) {
        var query = client.from(_entries).select(_select).eq('company_id', companyId);
        if (status != null) query = query.eq('status', status);
        return query
            .order('entry_date', ascending: false)
            .order('entry_no', ascending: false, nullsFirst: true)
            .order('line_no', referencedTable: 'journal_lines')
            .range(offset, offset + limit - 1);
      });

  Future<MyResponse<dynamic, dynamic>> getEntry(String id) => callAPI((client) => client
      .from(_entries)
      .select(_select)
      .eq('id', id)
      .order('line_no', referencedTable: 'journal_lines')
      .single());

  /// Creates (no [entryId]) or updates a draft and its lines; posts it too
  /// when [post]. Returns the entry id.
  Future<MyResponse<dynamic, dynamic>> saveEntry({
    required String companyId,
    String? entryId,
    required String entryDate,
    required String description,
    String? reference,
    required String entryType,
    required List<Map<String, dynamic>> lines,
    required bool post,
  }) =>
      callAPI((client) => client.rpc('save_journal_entry', params: {
            'p_company_id': companyId,
            'p_entry_id': entryId,
            'p_entry_date': entryDate,
            'p_description': description,
            'p_reference': reference,
            'p_entry_type': entryType,
            'p_lines': lines,
            'p_post': post,
          }));

  Future<MyResponse<dynamic, dynamic>> postEntry(String id) =>
      callAPI((client) => client.rpc('post_journal_entry', params: {'p_entry_id': id}));

  /// Returns the new reversing entry's id.
  Future<MyResponse<dynamic, dynamic>> reverseEntry({required String id, required String entryDate}) =>
      callAPI((client) => client.rpc('reverse_journal_entry', params: {
            'p_entry_id': id,
            'p_entry_date': entryDate,
          }));

  /// Drafts only (RLS). Returns the deleted rows: empty means not allowed.
  Future<MyResponse<dynamic, dynamic>> deleteDraft(String id) =>
      callAPI((client) => client.from(_entries).delete().eq('id', id).eq('status', 'draft').select('id'));
}
