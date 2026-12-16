import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/utils/money.dart';

void main() {
  group('Money', () {
    test('parse accepts common input and rejects the rest', () {
      expect(Money.parse('1,234.5'), 123450);
      expect(Money.parse('0.10'), 10);
      expect(Money.parse('.5'), 50);
      expect(Money.parse('100'), 10000);
      expect(Money.parse('12.'), 1200);
      expect(Money.parse(''), isNull);
      expect(Money.parse('.'), isNull);
      expect(Money.parse('1.234'), isNull);
      expect(Money.parse('-5'), isNull);
      expect(Money.parse('abc'), isNull);
      expect(Money.parse('1000000000000'), isNull); // over the cap
    });

    test('is exact where doubles are not', () {
      final cents = [Money.parse('0.1')!, Money.parse('0.2')!].reduce((a, b) => a + b);
      expect(cents, 30);
      expect(Money.toJson(cents), '0.30');
    });

    test('toJson / fromJson round-trip', () {
      expect(Money.toJson(123450), '1234.50');
      expect(Money.toJson(5), '0.05');
      expect(Money.toJson(-250), '-2.50');
      expect(Money.fromJson(1234.5), 123450);
      expect(Money.fromJson(100), 10000);
      expect(Money.fromJson('19.99'), 1999);
      expect(Money.fromJson(0.29), 29); // 0.29 * 100 = 28.999… rounds to 29
      expect(Money.fromJson(null), 0);
    });

    test('format groups thousands', () {
      expect(Money.format(123456789, 'en'), '1,234,567.89');
      expect(Money.toInput(0), '');
    });
  });

  group('JournalEntryModel.fromJson', () {
    final json = {
      'id': 'e1',
      'entry_no': 3,
      'entry_date': '2026-11-02',
      'description': 'Owner invested cash',
      'reference': '',
      'entry_type': 'general',
      'status': 'posted',
      'reversed_by_no': null,
      'reversal_of_no': null,
      'journal_lines': [
        {
          'id': 'l2',
          'line_no': 2,
          'account_id': 'a2',
          'debit': 0,
          'credit': 5000.0,
          'accounts': {'code': '3000', 'name': 'Capital'},
        },
        {
          'id': 'l1',
          'line_no': 1,
          'account_id': 'a1',
          'debit': 5000.0,
          'credit': 0,
          'accounts': {'code': '1010', 'name': 'Cash at Bank'},
        },
      ],
    };

    test('parses header, sorts lines and totals them', () {
      final e = JournalEntryModel.fromJson(json)!;
      expect(e.entryNo, 3);
      expect(formatEntryNo(e.entryNo!), 'JE-0003');
      expect(e.date, DateTime(2026, 11, 2));
      expect(e.reference, isNull);
      expect(e.lines.map((l) => l.lineNo), [1, 2]);
      expect(e.lines.first.accountName, 'Cash at Bank');
      expect(e.totalDebit, 500000);
      expect(e.totalCredit, 500000);
      expect(e.canReverse, isTrue);
    });

    test('reversed, draft and closing entries cannot be reversed', () {
      expect(JournalEntryModel.fromJson({...json, 'reversed_by_no': 4})!.canReverse, isFalse);
      expect(JournalEntryModel.fromJson({...json, 'status': 'draft', 'entry_no': null})!.canReverse, isFalse);
      expect(JournalEntryModel.fromJson({...json, 'entry_type': 'closing'})!.canReverse, isFalse);
    });

    test('rejects a row without a date', () {
      expect(JournalEntryModel.fromJson({...json, 'entry_date': null}), isNull);
    });

    test('line draft sends exact decimal strings', () {
      const line = JournalLineDraft(key: 0, accountId: 'a1', debit: 150025);
      expect(line.toJson(), {'account_id': 'a1', 'debit': '1500.25', 'credit': '0.00', 'memo': ''});
      expect(line.isComplete, isTrue);
      expect(const JournalLineDraft(key: 1, accountId: 'a1').isComplete, isFalse);
      expect(const JournalLineDraft(key: 2).isEmpty, isTrue);
    });
  });
}
