import '../../utils/money.dart';

/// A row of `expense_categories`: a plain name ("Electricity") mapped to an
/// expense account. Built-in categories have a [key] the app translates.
class ExpenseCategoryModel {
  const ExpenseCategoryModel({
    required this.id,
    required this.name,
    required this.accountId,
    this.key,
    this.icon = 'receipt',
    this.isActive = true,
    this.sort = 100,
  });

  final String id;
  final String? key;
  final String name;
  final String icon;
  final String accountId;
  final bool isActive;
  final int sort;

  static ExpenseCategoryModel? fromJson(Map<String, dynamic> json) {
    final accountId = json['account_id'];
    final name = json['name'];
    if (accountId is! String || name is! String) return null;
    final key = json['key'];
    final icon = json['icon'];
    final sort = json['sort'];
    return ExpenseCategoryModel(
      id: json['id']?.toString() ?? '',
      key: key is String && key.isNotEmpty ? key : null,
      name: name,
      icon: icon is String && icon.isNotEmpty ? icon : 'receipt',
      accountId: accountId,
      isActive: json['is_active'] != false,
      sort: sort is int ? sort : 100,
    );
  }
}

/// `expense_status` in Postgres.
enum ExpenseStatus {
  paid,
  unpaid,
  voided;

  static ExpenseStatus fromJson(Object? value) => switch (value) {
        'unpaid' => unpaid,
        'voided' => voided,
        _ => paid,
      };
}

/// A row of `expenses`.
class ExpenseModel {
  const ExpenseModel({
    required this.id,
    required this.date,
    required this.categoryId,
    required this.amount,
    required this.status,
    this.paidFromAccountId,
    this.paidDate,
    this.payee,
    this.note,
    this.receiptPath,
    this.journalEntryId,
    this.paymentEntryId,
    this.voidReason,
  });

  final String id;
  final DateTime date;
  final String categoryId;

  /// Sen.
  final int amount;
  final ExpenseStatus status;
  final String? paidFromAccountId;
  final DateTime? paidDate;

  /// Who was paid, e.g. "TNB".
  final String? payee;
  final String? note;

  /// Path in the `receipts` storage bucket.
  final String? receiptPath;
  final String? journalEntryId;
  final String? paymentEntryId;
  final String? voidReason;

  bool get isUnpaid => status == ExpenseStatus.unpaid;
  bool get isVoided => status == ExpenseStatus.voided;

  static ExpenseModel? fromJson(Map<String, dynamic> json) {
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
    final d = date(json['expense_date']);
    final categoryId = json['category_id'];
    if (d == null || categoryId is! String) return null;
    return ExpenseModel(
      id: json['id']?.toString() ?? '',
      date: d,
      categoryId: categoryId,
      amount: Money.fromJson(json['amount']),
      status: ExpenseStatus.fromJson(json['status']),
      paidFromAccountId: text(json['paid_from_account_id']),
      paidDate: date(json['paid_date']),
      payee: text(json['payee']),
      note: text(json['note']),
      receiptPath: text(json['receipt_path']),
      journalEntryId: text(json['journal_entry_id']),
      paymentEntryId: text(json['payment_entry_id']),
      voidReason: text(json['void_reason']),
    );
  }
}

/// A receipt photo picked on the device, waiting to be uploaded.
class ReceiptFile {
  const ReceiptFile({required this.bytes, required this.extension});

  final List<int> bytes;

  /// Lower case, without the dot: jpg, png, webp, heic.
  final String extension;

  String get contentType => switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        _ => 'image/jpeg',
      };
}
