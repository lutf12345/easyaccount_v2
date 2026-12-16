import '../../utils/money.dart';

/// `entry_type` in Postgres. Closing and reversing entries are created by
/// the system; users pick general or adjusting.
enum EntryType {
  general,
  adjusting,
  closing,
  reversing;

  static EntryType fromJson(Object? value) => switch (value) {
        'adjusting' => EntryType.adjusting,
        'closing' => EntryType.closing,
        'reversing' => EntryType.reversing,
        _ => EntryType.general,
      };

  String toJson() => name;

  static const List<EntryType> userSelectable = [general, adjusting];
}

/// `entry_status` in Postgres.
enum EntryStatus {
  draft,
  posted;

  static EntryStatus fromJson(Object? value) =>
      value == 'posted' ? EntryStatus.posted : EntryStatus.draft;

  String toJson() => name;
}

/// `JE-0007`. Drafts have no number yet.
/// Who or what wrote an entry (`entry_source` in Postgres).
enum EntrySource {
  manual,
  opening,
  owner,
  sale,
  saleCogs,
  expense,
  stockPurchase,
  stockAdjustment;

  static EntrySource fromJson(Object? value) => switch (value) {
        'opening' => opening,
        'owner' => owner,
        'sale' => sale,
        'sale_cogs' => saleCogs,
        'expense' => expense,
        'stock_purchase' => stockPurchase,
        'stock_adjustment' => stockAdjustment,
        _ => manual,
      };

  /// Written by the app from an everyday screen, not typed as a journal entry.
  bool get isAutomatic => this != manual;
}

String formatEntryNo(int no) => 'JE-${no.toString().padLeft(4, '0')}';

/// A row of `journal_lines`, with its account's code and name embedded.
class JournalLineModel {
  const JournalLineModel({
    required this.id,
    required this.lineNo,
    required this.accountId,
    required this.accountCode,
    required this.accountName,
    required this.debit,
    required this.credit,
    this.memo,
  });

  final String id;
  final int lineNo;
  final String accountId;
  final String accountCode;
  final String accountName;

  /// In sen. Exactly one of [debit] / [credit] is above zero.
  final int debit;
  final int credit;
  final String? memo;

  bool get isDebit => debit > 0;

  factory JournalLineModel.fromJson(Map<String, dynamic> json) {
    final account = json['accounts'];
    final memo = json['memo'];
    final lineNo = json['line_no'];
    return JournalLineModel(
      id: json['id']?.toString() ?? '',
      lineNo: lineNo is int ? lineNo : 0,
      accountId: json['account_id']?.toString() ?? '',
      accountCode: account is Map ? account['code']?.toString() ?? '' : '',
      accountName: account is Map && account['name'] is String ? account['name'] as String : '',
      debit: Money.fromJson(json['debit']),
      credit: Money.fromJson(json['credit']),
      memo: memo is String && memo.isNotEmpty ? memo : null,
    );
  }
}

/// A row of `journal_entries` with its lines.
class JournalEntryModel {
  const JournalEntryModel({
    required this.id,
    required this.date,
    required this.description,
    required this.type,
    required this.status,
    this.entryNo,
    this.reference,
    this.reversedByNo,
    this.reversalOfNo,
    this.lines = const [],
    this.source = EntrySource.manual,
  });

  final String id;

  /// Null while a draft.
  final int? entryNo;
  final DateTime date;
  final String description;
  final String? reference;
  final EntryType type;
  final EntryStatus status;

  /// Number of the entry that reversed this one.
  final int? reversedByNo;

  /// Number of the entry this one reverses.
  final int? reversalOfNo;

  /// Ordered by line number.
  final List<JournalLineModel> lines;

  final EntrySource source;

  bool get isDraft => status == EntryStatus.draft;
  bool get isReversed => reversedByNo != null;

  /// Posted general/adjusting entries that haven't been reversed yet.
  bool get canReverse =>
      status == EntryStatus.posted &&
      !isReversed &&
      (type == EntryType.general || type == EntryType.adjusting);

  JournalEntryModel copyWith({int? reversedByNo}) => JournalEntryModel(
        id: id,
        entryNo: entryNo,
        date: date,
        description: description,
        reference: reference,
        type: type,
        status: status,
        reversedByNo: reversedByNo ?? this.reversedByNo,
        reversalOfNo: reversalOfNo,
        lines: lines,
        source: source,
      );

  int get totalDebit => lines.fold(0, (sum, l) => sum + l.debit);
  int get totalCredit => lines.fold(0, (sum, l) => sum + l.credit);

  /// Debit lines first, then credits: the textbook journal layout.
  List<JournalLineModel> get linesDebitFirst => [
        ...lines.where((l) => l.isDebit),
        ...lines.where((l) => !l.isDebit),
      ];

  /// Null when the row has no valid date.
  static JournalEntryModel? fromJson(Map<String, dynamic> json) {
    final rawDate = json['entry_date'];
    final date = rawDate is String ? DateTime.tryParse(rawDate) : null;
    if (date == null) return null;
    final rawLines = json['journal_lines'];
    final lines = rawLines is List
        ? (rawLines.whereType<Map<String, dynamic>>().map(JournalLineModel.fromJson).toList()
          ..sort((a, b) => a.lineNo.compareTo(b.lineNo)))
        : <JournalLineModel>[];
    final reference = json['reference'];
    int? intOrNull(Object? v) => v is int ? v : null;
    return JournalEntryModel(
      id: json['id']?.toString() ?? '',
      entryNo: intOrNull(json['entry_no']),
      date: date,
      description: json['description'] is String ? json['description'] as String : '',
      reference: reference is String && reference.isNotEmpty ? reference : null,
      type: EntryType.fromJson(json['entry_type']),
      status: EntryStatus.fromJson(json['status']),
      reversedByNo: intOrNull(json['reversed_by_no']),
      reversalOfNo: intOrNull(json['reversal_of_no']),
      lines: lines,
      source: EntrySource.fromJson(json['source_type']),
    );
  }
}

/// One line as edited in the form. Amounts in sen.
class JournalLineDraft {
  const JournalLineDraft({
    required this.key,
    this.accountId,
    this.debit = 0,
    this.credit = 0,
    this.memo = '',
  });

  /// Stable id for widget keys and text controllers; not stored.
  final int key;
  final String? accountId;
  final int debit;
  final int credit;
  final String memo;

  bool get isEmpty => accountId == null && debit == 0 && credit == 0 && memo.trim().isEmpty;

  /// An account and exactly one side filled in.
  bool get isComplete => accountId != null && ((debit > 0) != (credit > 0));

  JournalLineDraft copyWith({String? accountId, int? debit, int? credit, String? memo}) => JournalLineDraft(
        key: key,
        accountId: accountId ?? this.accountId,
        debit: debit ?? this.debit,
        credit: credit ?? this.credit,
        memo: memo ?? this.memo,
      );

  Map<String, dynamic> toJson() => {
        'account_id': accountId,
        'debit': Money.toJson(debit),
        'credit': Money.toJson(credit),
        'memo': memo.trim(),
      };
}
