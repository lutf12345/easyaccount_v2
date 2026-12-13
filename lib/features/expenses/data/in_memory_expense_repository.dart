import 'package:uuid/uuid.dart';

import '../domain/expense.dart';

/// Demo-mode expense storage. Only [ExpenseService] writes to it.
class InMemoryExpenseRepository {
  InMemoryExpenseRepository() {
    for (final (name, code) in defaultExpenseCategories) {
      final c = ExpenseCategory(id: _uuid.v4(), name: name, accountCode: code);
      _categories[c.id] = c;
    }
  }

  static const _uuid = Uuid();

  final _categories = <String, ExpenseCategory>{};
  final _expenses = <String, Expense>{};
  final _keys = <String, String>{};
  var _counter = 0;

  Future<List<ExpenseCategory>> categories() async => _categories.values.toList();

  ExpenseCategory? categoryById(String id) => _categories[id];

  Future<Expense?> byId(String id) async => _expenses[id];

  Future<List<Expense>> all() async => _expenses.values.toList();

  String? idForKey(String key) => _keys[key];

  String nextNumber() => 'E-${(++_counter).toString().padLeft(6, '0')}';

  void save(Expense e, {String? idempotencyKey}) {
    _expenses[e.id] = e;
    if (idempotencyKey != null) _keys[idempotencyKey] = e.id;
  }
}
