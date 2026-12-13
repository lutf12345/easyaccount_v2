import '../../../core/money/money.dart';

enum ExpenseStatus {
  pendingApproval('Waiting for approval'),
  approved('Approved'),
  rejected('Rejected'),
  reversed('Reversed');

  const ExpenseStatus(this.label);

  final String label;
}

/// Where the money for an expense came from, and the account credited.
enum ExpensePaidFrom {
  cash('Cash', '1000'),
  bank('Bank, card or transfer', '1100'),
  unpaid('Not paid yet (owed to supplier)', '2000');

  const ExpensePaidFrom(this.label, this.accountCode);

  final String label;
  final String accountCode;
}

class ExpenseCategory {
  const ExpenseCategory({required this.id, required this.name, required this.accountCode});

  final String id;
  final String name;

  /// Expense account debited when an expense in this category is approved.
  final String accountCode;
}

/// PRD 4.5 categories and the accounts they post to (docs/PLAN.md §5).
const defaultExpenseCategories = <(String, String)>[
  ('Ingredients', '5000'),
  ('Rent', '6000'),
  ('Electricity', '6100'),
  ('Water', '6110'),
  ('Salaries', '6200'),
  ('Packaging', '6600'),
  ('Transportation', '6400'),
  ('Maintenance', '6500'),
  ('Marketing', '6300'),
  ('Miscellaneous', '6990'),
];

class ExpenseInput {
  const ExpenseInput({
    required this.name,
    required this.categoryId,
    required this.amount,
    required this.date,
    required this.paidFrom,
    required this.supplierName,
    required this.description,
  });

  final String name;
  final String categoryId;
  final Money amount;
  final DateTime date;
  final ExpensePaidFrom paidFrom;
  final String supplierName;
  final String description;
}

class Expense {
  const Expense({
    required this.id,
    required this.expenseNo,
    required this.name,
    required this.category,
    required this.amount,
    required this.date,
    required this.paidFrom,
    required this.supplierName,
    required this.description,
    required this.createdBy,
    required this.createdByName,
    required this.createdAt,
    required this.status,
    this.approvedBy,
    this.approvedAt,
    this.rejectionReason,
    this.journalEntryId,
    this.reversalEntryId,
    this.reversalReason,
  });

  final String id;
  final String expenseNo;
  final String name;
  final ExpenseCategory category;
  final Money amount;
  final DateTime date;
  final ExpensePaidFrom paidFrom;
  final String supplierName;
  final String description;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;
  final ExpenseStatus status;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? rejectionReason;
  final String? journalEntryId;
  final String? reversalEntryId;
  final String? reversalReason;

  Expense copyWith({
    ExpenseStatus? status,
    String? approvedBy,
    DateTime? approvedAt,
    String? rejectionReason,
    String? journalEntryId,
    String? reversalEntryId,
    String? reversalReason,
  }) =>
      Expense(
        id: id,
        expenseNo: expenseNo,
        name: name,
        category: category,
        amount: amount,
        date: date,
        paidFrom: paidFrom,
        supplierName: supplierName,
        description: description,
        createdBy: createdBy,
        createdByName: createdByName,
        createdAt: createdAt,
        status: status ?? this.status,
        approvedBy: approvedBy ?? this.approvedBy,
        approvedAt: approvedAt ?? this.approvedAt,
        rejectionReason: rejectionReason ?? this.rejectionReason,
        journalEntryId: journalEntryId ?? this.journalEntryId,
        reversalEntryId: reversalEntryId ?? this.reversalEntryId,
        reversalReason: reversalReason ?? this.reversalReason,
      );
}

enum ExpenseErrorCode { invalid, notAuthorised, notFound, wrongStatus, periodClosed }

class ExpenseException implements Exception {
  const ExpenseException(this.code, this.message);

  final ExpenseErrorCode code;
  final String message;

  @override
  String toString() => message;
}
