import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../model/network/my_response.dart';
import 'base_services.dart';

/// Expense categories, expenses and receipt photos.
class ExpenseServices extends BaseServices {
  ExpenseServices({super.client});

  static const String _categories = 'expense_categories';
  static const String _expenses = 'expenses';
  static const String receiptsBucket = 'receipts';
  static const String _categoryColumns = 'id, key, name, icon, account_id, is_active, sort';

  /// In display order.
  Future<MyResponse<dynamic, dynamic>> getCategories({required String companyId}) => callAPI((client) => client
      .from(_categories)
      .select(_categoryColumns)
      .eq('company_id', companyId)
      .order('sort')
      .order('name'));

  Future<MyResponse<dynamic, dynamic>> createCategory({
    required String companyId,
    required Map<String, dynamic> values,
  }) =>
      callAPI((client) =>
          client.from(_categories).insert({...values, 'company_id': companyId}).select(_categoryColumns).single());

  Future<MyResponse<dynamic, dynamic>> updateCategory({required String id, required Map<String, dynamic> values}) =>
      callAPI((client) => client.from(_categories).update(values).eq('id', id).select(_categoryColumns).single());

  /// Newest first. Dates are `yyyy-MM-dd`; [unpaidOnly] ignores the range.
  Future<MyResponse<dynamic, dynamic>> getExpenses({
    required String companyId,
    String? from,
    String? to,
    bool unpaidOnly = false,
  }) =>
      callAPI((client) {
        var query = client.from(_expenses).select().eq('company_id', companyId);
        if (unpaidOnly) {
          query = query.eq('status', 'unpaid');
        } else {
          if (from != null) query = query.gte('expense_date', from);
          if (to != null) query = query.lte('expense_date', to);
        }
        return query.order('expense_date', ascending: false).order('created_at', ascending: false);
      });

  /// Returns the new expense id. [paidFromAccountId] null = not paid yet.
  Future<MyResponse<dynamic, dynamic>> recordExpense({
    required String companyId,
    required String date,
    required String categoryId,
    required String amount,
    String? paidFromAccountId,
    String? payee,
    String? note,
    String? receiptPath,
  }) =>
      callAPI((client) => client.rpc('record_expense', params: {
            'p_company_id': companyId,
            'p_date': date,
            'p_category_id': categoryId,
            'p_amount': amount,
            'p_paid_from_account_id': paidFromAccountId,
            'p_payee': payee,
            'p_note': note,
            'p_receipt_path': receiptPath,
          }));

  Future<MyResponse<dynamic, dynamic>> payExpense({
    required String expenseId,
    required String paidFromAccountId,
    required String date,
  }) =>
      callAPI((client) => client.rpc('pay_expense', params: {
            'p_expense_id': expenseId,
            'p_paid_from_account_id': paidFromAccountId,
            'p_date': date,
          }));

  Future<MyResponse<dynamic, dynamic>> voidExpense({
    required String expenseId,
    required String date,
    required String reason,
  }) =>
      callAPI((client) => client.rpc('void_expense', params: {
            'p_expense_id': expenseId,
            'p_date': date,
            'p_reason': reason,
          }));

  /// Uploads to `receipts/<path>`; returns the stored path.
  Future<MyResponse<dynamic, dynamic>> uploadReceipt({
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) =>
      callAPI((client) => client.storage
          .from(receiptsBucket)
          .uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType)));

  /// A link to view a receipt for [seconds].
  Future<MyResponse<dynamic, dynamic>> receiptUrl({required String path, int seconds = 600}) =>
      callAPI((client) => client.storage.from(receiptsBucket).createSignedUrl(path, seconds));
}
