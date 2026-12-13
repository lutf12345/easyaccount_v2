import 'package:decimal/decimal.dart';

import '../../../core/auth/session.dart';
import '../../../core/money/money.dart';
import '../domain/journal.dart';
import 'in_memory_ledger_repository.dart';

/// Realistic opening activity for the demo business: the owner puts in
/// capital and sets up the shop. Development and demo mode only.
///
/// There are no sales here; sales arrive with the POS in Phase 2, so the
/// dashboard honestly shows zero sales until then.
void seedDemoLedger(InMemoryLedgerRepository ledger, {required DateTime today}) {
  final ownerId = DemoAuthRepository().demoSessions.first.user.id;
  final monthStart = DateTime(today.year, today.month, 1);

  String id(String code) => ledger.accountByCodeSync(code).id;
  Money rm(String v) => Money(Decimal.parse(v));

  void post(String key, String description, List<JournalLineInput> lines,
      {JournalSource source = JournalSource.manual}) {
    ledger.postSync(
      JournalDraft(
        date: monthStart,
        description: description,
        lines: lines,
        source: source,
      ),
      idempotencyKey: 'demo-seed-$key',
      actorId: ownerId,
    );
  }

  post('capital', 'Owner capital introduced', [
    JournalLineInput(accountId: id('1100'), debit: rm('60000.00')),
    JournalLineInput(accountId: id('3000'), credit: rm('60000.00')),
  ]);
  post('equipment', 'Griddle, fryer and chiller (Kedai Peralatan Dapur)', [
    JournalLineInput(accountId: id('1500'), debit: rm('18450.00')),
    JournalLineInput(accountId: id('1100'), credit: rm('18450.00')),
  ]);
  post('pos', 'POS tablet and receipt printer', [
    JournalLineInput(accountId: id('1520'), debit: rm('3280.00')),
    JournalLineInput(accountId: id('1100'), credit: rm('3280.00')),
  ]);
  post('deposit', 'Shop lot rental deposit (2 months)', [
    JournalLineInput(accountId: id('1420'), debit: rm('9000.00')),
    JournalLineInput(accountId: id('1100'), credit: rm('9000.00')),
  ]);
  post('rent', 'Shop lot rent for the month', [
    JournalLineInput(accountId: id('6000'), debit: rm('4500.00')),
    JournalLineInput(accountId: id('1100'), credit: rm('4500.00')),
  ]);
  post('float', 'Cash float for the till', [
    JournalLineInput(accountId: id('1020'), debit: rm('300.00')),
    JournalLineInput(accountId: id('1100'), credit: rm('300.00')),
  ]);
}
