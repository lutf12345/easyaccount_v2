import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/journal_repository.dart';
import '../base_view_model.dart';

part 'journal_entry_form_state.dart';

/// One journal entry being written or edited. Owned by the form page
/// (provided locally), so it starts fresh every time.
class JournalEntryFormViewModel extends BaseViewModel {
  JournalEntryFormViewModel({
    required this.companyId,
    JournalEntryModel? existing,
    AccountRepository? accountRepository,
    JournalRepository? journalRepository,
    DateTime? today,
  })  : _existingId = existing?.id,
        _accounts = accountRepository ?? AccountRepository(),
        _journal = journalRepository ?? JournalRepository() {
    final now = today ?? DateTime.now();
    final lines = existing?.lines
            .map((l) => JournalLineDraft(
                  key: _nextKey++,
                  accountId: l.accountId,
                  debit: l.debit,
                  credit: l.credit,
                  memo: l.memo ?? '',
                ))
            .toList() ??
        [];
    // Always at least two rows to fill in: one debit, one credit.
    while (lines.length < 2) {
      lines.add(JournalLineDraft(key: _nextKey++));
    }
    _state = JournalEntryFormState(
      date: existing?.date ?? DateTime(now.year, now.month, now.day),
      type: existing?.type ?? EntryType.general,
      description: existing?.description ?? '',
      reference: existing?.reference ?? '',
      lines: lines,
    );
  }

  final String companyId;
  final String? _existingId;
  final AccountRepository _accounts;
  final JournalRepository _journal;
  int _nextKey = 0;

  late JournalEntryFormState _state;
  JournalEntryFormState get state => _state;

  bool get isEdit => _existingId != null;

  void _updateState(JournalEntryFormState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> loadAccounts() async {
    if (_state.isLoadingAccounts) return;
    _updateState(_state.copyWith(isLoadingAccounts: true));
    final res = await _accounts.getAccounts(companyId: companyId);
    if (res.isComplete) {
      _updateState(_state.copyWith(isLoadingAccounts: false, accounts: res.data ?? const []));
    } else {
      _state = _state.copyWith(isLoadingAccounts: false);
      notify(res);
    }
  }

  void setDate(DateTime date) => _updateState(_state.copyWith(date: DateTime(date.year, date.month, date.day)));

  void setType(EntryType type) => _updateState(_state.copyWith(type: type));

  void setDescription(String value) => _updateState(_state.copyWith(description: value));

  void setReference(String value) => _updateState(_state.copyWith(reference: value));

  void addLine() => _updateState(_state.copyWith(lines: [..._state.lines, JournalLineDraft(key: _nextKey++)]));

  /// Keeps at least two rows.
  void removeLine(int key) {
    final lines = _state.lines.where((l) => l.key != key).toList();
    while (lines.length < 2) {
      lines.add(JournalLineDraft(key: _nextKey++));
    }
    _updateState(_state.copyWith(lines: lines));
  }

  void setAccount(int key, String accountId) => _updateLine(key, (l) => l.copyWith(accountId: accountId));

  /// A line is one side only: typing a debit clears its credit.
  void setDebit(int key, int cents) =>
      _updateLine(key, (l) => l.copyWith(debit: cents, credit: cents > 0 ? 0 : l.credit));

  void setCredit(int key, int cents) =>
      _updateLine(key, (l) => l.copyWith(credit: cents, debit: cents > 0 ? 0 : l.debit));

  void _updateLine(int key, JournalLineDraft Function(JournalLineDraft) change) => _updateState(
        _state.copyWith(lines: [for (final l in _state.lines) l.key == key ? change(l) : l]),
      );

  /// Saves the draft, or saves and posts when [post]. On success the
  /// response holds the saved entry; failures go to the page via [notify].
  Future<MyResponse<JournalEntryModel, dynamic>> save({required bool post}) async {
    if (_state.isSaving) return MyResponse.error(S.current.errorGeneric);
    if (post ? !_state.canPost : !_state.canSaveDraft) return MyResponse.error(S.current.errorGeneric);
    _updateState(_state.copyWith(isSaving: true));

    final res = await _journal.saveEntry(
      companyId: companyId,
      post: post,
      draft: JournalEntryDraft(
        id: _existingId,
        date: _state.date,
        description: _state.description,
        reference: _state.reference,
        type: _state.type,
        lines: _state.filledLines,
      ),
    );

    _state = _state.copyWith(isSaving: false);
    if (res.isComplete) {
      notifyListeners();
    } else {
      notify(res);
    }
    return res;
  }
}
