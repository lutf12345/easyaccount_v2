import '../../../core/money/money.dart';
import '../../expenses/domain/expense.dart';

class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.contact = '',
    this.phone = '',
    this.email = '',
    this.termsDays = 14,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String contact;
  final String phone;
  final String email;

  /// Days after the invoice date that payment is due.
  final int termsDays;
  final bool isActive;
}

/// One line of a credit sale, such as a catering order. [amount] is what
/// the customer is charged for it (including SST when prices include tax).
class InvoiceLine {
  const InvoiceLine({required this.description, required this.revenueCode, required this.amount});

  final String description;

  /// 4000 food, 4100 beverages or 4200 other revenue.
  final String revenueCode;
  final Money amount;
}

class CustomerReceipt {
  const CustomerReceipt({
    required this.id,
    required this.date,
    required this.amount,
    required this.paidTo,
    required this.journalEntryId,
  });

  final String id;
  final DateTime date;
  final Money amount;

  /// Cash or bank.
  final ExpensePaidFrom paidTo;
  final String journalEntryId;
}

/// A credit sale: posted as Dr Accounts Receivable, Cr revenue and SST.
class CustomerInvoice {
  CustomerInvoice({
    required this.id,
    required this.invoiceNo,
    required this.customerId,
    required this.date,
    required this.dueDate,
    required this.lines,
    required this.tax,
    required this.total,
    required this.journalEntryId,
    this.receipts = const [],
  });

  final String id;
  final int invoiceNo;
  final String customerId;
  final DateTime date;
  final DateTime dueDate;
  final List<InvoiceLine> lines;
  final Money tax;
  final Money total;
  final String journalEntryId;
  final List<CustomerReceipt> receipts;

  Money get received => receipts.fold(Money.zero, (s, r) => s + r.amount);
  Money get outstanding => total - received;
  bool get isPaid => outstanding.isZero;

  CustomerInvoice withReceipt(CustomerReceipt r) => CustomerInvoice(
        id: id,
        invoiceNo: invoiceNo,
        customerId: customerId,
        date: date,
        dueDate: dueDate,
        lines: lines,
        tax: tax,
        total: total,
        journalEntryId: journalEntryId,
        receipts: [...receipts, r],
      );
}

class ReceivableAgeing {
  ReceivableAgeing(this.customer);

  final Customer customer;
  var notDue = Money.zero;
  var overdue1to30 = Money.zero;
  var overdue31to60 = Money.zero;
  var overdueOver60 = Money.zero;

  Money get total => notDue + overdue1to30 + overdue31to60 + overdueOver60;
}

enum ReceivablesErrorCode { notAuthorised, invalid, notFound }

class ReceivablesException implements Exception {
  const ReceivablesException(this.code, this.message);

  final ReceivablesErrorCode code;
  final String message;

  @override
  String toString() => 'ReceivablesException(${code.name}): $message';
}
