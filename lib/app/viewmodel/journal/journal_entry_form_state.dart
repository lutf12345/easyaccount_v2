part of 'journal_entry_form_view_model.dart';

/// Why an entry can't be posted yet (null when it can).
enum PostBlocker { noDescription, incompleteLine, tooFewLines, unbalanced }

class JournalEntryFormState {
  const JournalEntryFormState({
    required this.date,
    this.type = EntryType.general,
    this.description = '',
    this.reference = '',
    this.lines = const [],
    this.accounts = const [],
    this.isLoadingAccounts = false,
    this.isSaving = false,
  });

  final DateTime date;
  final EntryType type;
  final String description;
  final String reference;
  final List<JournalLineDraft> lines;

  /// Every account of the company, by code. The picker offers active ones.
  final List<AccountModel> accounts;
  final bool isLoadingAccounts;
  final bool isSaving;

  List<AccountModel> get activeAccounts => accounts.where((a) => a.isActive).toList();

  AccountModel? accountById(String? id) {
    if (id == null) return null;
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  int get totalDebit => lines.fold(0, (sum, l) => sum + l.debit);
  int get totalCredit => lines.fold(0, (sum, l) => sum + l.credit);

  /// Debits minus credits.
  int get difference => totalDebit - totalCredit;

  /// Lines with something typed in, without blank rows.
  List<JournalLineDraft> get filledLines => lines.where((l) => !l.isEmpty).toList();

  bool get hasIncompleteLine => filledLines.any((l) => !l.isComplete);

  /// A draft needs a description and only complete lines.
  bool get canSaveDraft => description.trim().isNotEmpty && !hasIncompleteLine && !isSaving;

  PostBlocker? get postBlocker {
    if (description.trim().isEmpty) return PostBlocker.noDescription;
    if (hasIncompleteLine) return PostBlocker.incompleteLine;
    if (filledLines.length < 2) return PostBlocker.tooFewLines;
    if (difference != 0 || totalDebit == 0) return PostBlocker.unbalanced;
    return null;
  }

  bool get canPost => postBlocker == null && !isSaving;

  JournalEntryFormState copyWith({
    DateTime? date,
    EntryType? type,
    String? description,
    String? reference,
    List<JournalLineDraft>? lines,
    List<AccountModel>? accounts,
    bool? isLoadingAccounts,
    bool? isSaving,
  }) =>
      JournalEntryFormState(
        date: date ?? this.date,
        type: type ?? this.type,
        description: description ?? this.description,
        reference: reference ?? this.reference,
        lines: lines ?? this.lines,
        accounts: accounts ?? this.accounts,
        isLoadingAccounts: isLoadingAccounts ?? this.isLoadingAccounts,
        isSaving: isSaving ?? this.isSaving,
      );
}
