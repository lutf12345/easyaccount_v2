import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';
import '../model/expense/expense_models.dart';
import '../model/network/my_response.dart';
import '../service/expense_services.dart';
import '../utils/dates.dart';
import '../utils/money.dart';

class ExpenseRepository {
  ExpenseRepository({ExpenseServices? services}) : _services = services ?? ExpenseServices();

  final ExpenseServices _services;

  Future<MyResponse<List<ExpenseCategoryModel>, dynamic>> getCategories({required String companyId}) async {
    final res = await _services.getCategories(companyId: companyId);
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(ExpenseCategoryModel.fromJson).whereType<ExpenseCategoryModel>().toList(),
    );
  }

  /// Creates a category, or updates [id]'s name, icon, account and active flag.
  Future<MyResponse<ExpenseCategoryModel, dynamic>> saveCategory({
    required String companyId,
    String? id,
    required String name,
    required String icon,
    required String accountId,
    bool isActive = true,
  }) async {
    final values = {'name': name.trim(), 'icon': icon, 'account_id': accountId, 'is_active': isActive};
    final res = id == null
        ? await _services.createCategory(companyId: companyId, values: values)
        : await _services.updateCategory(id: id, values: values);
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final data = res.data;
    final saved = data is Map<String, dynamic> ? ExpenseCategoryModel.fromJson(data) : null;
    return saved == null ? MyResponse.error(S.current.errorGeneric) : MyResponse.complete(saved);
  }

  Future<MyResponse<List<ExpenseModel>, dynamic>> getExpenses({
    required String companyId,
    DateTime? from,
    DateTime? to,
    bool unpaidOnly = false,
  }) async {
    final res = await _services.getExpenses(
      companyId: companyId,
      from: from == null ? null : Dates.toJson(from),
      to: to == null ? null : Dates.toJson(to),
      unpaidOnly: unpaidOnly,
    );
    if (!res.isComplete) return MyResponse.error(res.error ?? S.current.errorGeneric);
    final data = res.data;
    if (data is! List) return MyResponse.error(S.current.errorGeneric);
    return MyResponse.complete(
      data.whereType<Map<String, dynamic>>().map(ExpenseModel.fromJson).whereType<ExpenseModel>().toList(),
    );
  }

  /// Uploads [receipt] (if any) under the company's folder, then records the
  /// expense. Completes with the expense id.
  Future<MyResponse<String, dynamic>> recordExpense({
    required String companyId,
    required DateTime date,
    required String categoryId,
    required int amount,
    String? paidFromAccountId,
    String? payee,
    String? note,
    ReceiptFile? receipt,
  }) async {
    String? receiptPath;
    if (receipt != null) {
      final path = '$companyId/${DateTime.now().microsecondsSinceEpoch}.${receipt.extension}';
      final upload = await _services.uploadReceipt(
        path: path,
        bytes: Uint8List.fromList(receipt.bytes),
        contentType: receipt.contentType,
      );
      if (!upload.isComplete) return MyResponse.error(upload.error ?? S.current.errorReceiptUpload);
      receiptPath = path;
    }
    String? clean(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
    final res = await _services.recordExpense(
      companyId: companyId,
      date: Dates.toJson(date),
      categoryId: categoryId,
      amount: Money.toJson(amount),
      paidFromAccountId: paidFromAccountId,
      payee: clean(payee),
      note: clean(note),
      receiptPath: receiptPath,
    );
    if (!res.isComplete) return MyResponse.error(_mapError(res.error));
    final id = res.data;
    return id is String ? MyResponse.complete(id) : MyResponse.error(S.current.errorGeneric);
  }

  Future<MyResponse<void, dynamic>> payExpense({
    required String expenseId,
    required String paidFromAccountId,
    required DateTime date,
  }) async {
    final res = await _services.payExpense(
      expenseId: expenseId,
      paidFromAccountId: paidFromAccountId,
      date: Dates.toJson(date),
    );
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<void, dynamic>> voidExpense({
    required String expenseId,
    required DateTime date,
    required String reason,
  }) async {
    final res = await _services.voidExpense(expenseId: expenseId, date: Dates.toJson(date), reason: reason.trim());
    return res.isComplete ? MyResponse.complete(null) : MyResponse.error(_mapError(res.error));
  }

  Future<MyResponse<String, dynamic>> receiptUrl(String path) async {
    final res = await _services.receiptUrl(path: path);
    final url = res.data;
    return res.isComplete && url is String ? MyResponse.complete(url) : MyResponse.error(res.error ?? S.current.errorGeneric);
  }

  Object _mapError(Object? error) {
    if (error is PostgrestException) {
      final message = switch (error.message) {
        'invalid_amount' => S.current.validationAmount,
        'invalid_category' || 'category_account_invalid' => S.current.errorExpenseCategory,
        'invalid_cash_account' => S.current.errorPaymentAccount,
        'expense_not_unpaid' || 'expense_voided' => S.current.errorExpenseChanged,
        'payment_before_expense' || 'reversal_before_original' => S.current.errorDateBeforeExpense,
        'reason_required' => S.current.validationRequired,
        'fiscal_year_closed' => S.current.errorFiscalYearClosed,
        'account_inactive' => S.current.errorEntryInactiveAccount,
        'not_allowed' => S.current.errorNoPermission,
        _ => null,
      };
      if (message != null) return message;
      if (error.code == '23505') return S.current.errorCategoryNameTaken;
    }
    return error ?? S.current.errorGeneric;
  }
}
