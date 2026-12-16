import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/repository/journal_repository.dart';
import 'package:upsi_accounting/app/viewmodel/journal/journal_entry_form_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/journal/journal_view_model.dart';

import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository, cash, payable;

JournalEntryModel entry(String id, {int? no, DateTime? date, EntryStatus status = EntryStatus.posted}) =>
    JournalEntryModel(
      id: id,
      entryNo: status == EntryStatus.posted ? no : null,
      date: date ?? DateTime(2026, 11, 1),
      description: 'Entry $id',
      type: EntryType.general,
      status: status,
      lines: const [
        JournalLineModel(
            id: 'd', lineNo: 1, accountId: '1', accountCode: '1000', accountName: 'Cash', debit: 1000, credit: 0),
        JournalLineModel(
            id: 'c', lineNo: 2, accountId: '2', accountCode: '2000', accountName: 'AP', debit: 0, credit: 1000),
      ],
    );

class FakeJournalRepository extends JournalRepository {
  List<JournalEntryModel> pageOne = [];
  List<JournalEntryModel> pageTwo = [];
  JournalEntryDraft? lastDraft;
  bool? lastPost;
  MyResponse<JournalEntryModel, dynamic>? saveResult;
  MyResponse<JournalEntryModel, dynamic>? postResult;
  int nextNo = 10;

  @override
  Future<MyResponse<List<JournalEntryModel>, dynamic>> getEntries({
    required String companyId,
    JournalFilter filter = JournalFilter.all,
    int offset = 0,
  }) async =>
      MyResponse.complete(offset == 0 ? pageOne : pageTwo);

  @override
  Future<MyResponse<JournalEntryModel, dynamic>> saveEntry({
    required String companyId,
    required JournalEntryDraft draft,
    required bool post,
  }) async {
    lastDraft = draft;
    lastPost = post;
    return saveResult ??
        MyResponse.complete(entry(
          draft.id ?? 'saved',
          no: post ? nextNo++ : null,
          date: draft.date,
          status: post ? EntryStatus.posted : EntryStatus.draft,
        ));
  }

  @override
  Future<MyResponse<JournalEntryModel, dynamic>> postEntry(String id) async =>
      postResult ?? MyResponse.complete(entry(id, no: nextNo++));

  @override
  Future<MyResponse<JournalEntryModel, dynamic>> reverseEntry({
    required String id,
    required DateTime date,
  }) async =>
      MyResponse.complete(entry('rev-$id', no: nextNo++, date: date));

  @override
  Future<MyResponse<void, dynamic>> deleteDraft(String id) async => MyResponse.complete(null);
}

void main() {
  group('JournalEntryFormViewModel', () {
    late FakeJournalRepository journal;
    late JournalEntryFormViewModel vm;

    setUp(() {
      journal = FakeJournalRepository();
      vm = JournalEntryFormViewModel(
        companyId: 'c1',
        accountRepository: FakeAccountRepository(),
        journalRepository: journal,
        today: DateTime(2026, 11, 29, 15, 30),
      );
    });

    test('starts with two empty lines dated today', () {
      expect(vm.state.lines, hasLength(2));
      expect(vm.state.date, DateTime(2026, 11, 29));
      expect(vm.state.postBlocker, PostBlocker.noDescription);
    });

    test('loads active accounts for the picker', () async {
      await vm.loadAccounts();
      expect(vm.state.accounts, hasLength(3));
      expect(vm.state.activeAccounts.map((a) => a.code), ['1000', '2000']);
    });

    test('a line keeps one side only', () {
      final key = vm.state.lines.first.key;
      vm.setCredit(key, 500);
      vm.setDebit(key, 700);
      expect(vm.state.lines.first.debit, 700);
      expect(vm.state.lines.first.credit, 0);
    });

    test('post is blocked until described, complete and balanced', () {
      final [a, b] = vm.state.lines;
      vm.setDescription('Bought supplies on credit');
      expect(vm.state.postBlocker, PostBlocker.tooFewLines);

      vm.setAccount(a.key, cash.id);
      expect(vm.state.postBlocker, PostBlocker.incompleteLine);
      expect(vm.state.canSaveDraft, isFalse);

      vm.setDebit(a.key, 15000);
      vm.setAccount(b.key, payable.id);
      vm.setCredit(b.key, 10000);
      expect(vm.state.difference, 5000);
      expect(vm.state.postBlocker, PostBlocker.unbalanced);
      expect(vm.state.canSaveDraft, isTrue); // drafts may be unbalanced

      vm.setCredit(b.key, 15000);
      expect(vm.state.canPost, isTrue);
    });

    test('save posts only filled lines', () async {
      final [a, b] = vm.state.lines;
      vm
        ..setDescription('Cash sale')
        ..setAccount(a.key, cash.id)
        ..setDebit(a.key, 2500)
        ..setAccount(b.key, payable.id)
        ..setCredit(b.key, 2500)
        ..addLine();
      expect(vm.state.lines, hasLength(3));

      final res = await vm.save(post: true);

      expect(res.isComplete, isTrue);
      expect(journal.lastPost, isTrue);
      expect(journal.lastDraft?.lines, hasLength(2));
      expect(vm.state.isSaving, isFalse);
    });

    test('server rejection is published to the page', () async {
      final [a, b] = vm.state.lines;
      vm
        ..setDescription('x')
        ..setAccount(a.key, cash.id)
        ..setDebit(a.key, 100)
        ..setAccount(b.key, payable.id)
        ..setCredit(b.key, 100);
      journal.saveResult = MyResponse.error('fiscal year closed');

      final res = await vm.save(post: true);

      expect(res.isError, isTrue);
      expect(vm.response.status, ResponseStatus.ERROR);
    });

    test('removing lines keeps two rows', () {
      vm.removeLine(vm.state.lines.first.key);
      expect(vm.state.lines, hasLength(2));
    });

    test('editing a draft prefills it', () {
      final draft = entry('d1', status: EntryStatus.draft);
      final edit = JournalEntryFormViewModel(
        companyId: 'c1',
        existing: draft,
        accountRepository: FakeAccountRepository(),
        journalRepository: journal,
      );
      expect(edit.isEdit, isTrue);
      expect(edit.state.description, 'Entry d1');
      expect(edit.state.totalDebit, 1000);
    });
  });

  group('JournalViewModel', () {
    late FakeJournalRepository repo;
    late JournalViewModel vm;

    setUp(() {
      repo = FakeJournalRepository();
      vm = JournalViewModel(companyId: () => 'c1', repository: repo);
    });

    test('a full page means there may be more', () async {
      repo.pageOne = [for (var i = 0; i < JournalRepository.pageSize; i++) entry('e$i', no: i + 1)];
      repo.pageTwo = [entry('last', no: 99)];

      await vm.load();
      expect(vm.state.hasMore, isTrue);

      await vm.loadMore();
      expect(vm.state.entries, hasLength(JournalRepository.pageSize + 1));
      expect(vm.state.hasMore, isFalse);
    });

    test('upsert respects the filter and date order', () async {
      repo.pageOne = [entry('old', no: 1, date: DateTime(2026, 1, 1))];
      await vm.load();

      vm.upsert(entry('new', no: 2, date: DateTime(2026, 6, 1)));
      expect(vm.state.entries.map((e) => e.id), ['new', 'old']);

      await vm.setFilter(JournalFilter.draft);
      vm.upsert(entry('posted', no: 3));
      expect(vm.state.entries.map((e) => e.id), isNot(contains('posted')));
    });

    test('post replaces the draft with the posted entry', () async {
      final draft = entry('d1', status: EntryStatus.draft);
      repo.pageOne = [draft];
      await vm.load();

      final posted = await vm.post(draft);

      expect(posted?.entryNo, isNotNull);
      expect(vm.state.entries.single.isDraft, isFalse);
      expect(vm.state.busyEntryId, isNull);
    });

    test('reverse adds the reversal and marks the original', () async {
      final original = entry('e1', no: 1);
      repo.pageOne = [original];
      await vm.load();

      final reversal = await vm.reverse(original, DateTime(2026, 11, 5));

      expect(reversal, isNotNull);
      final updated = vm.state.entries.firstWhere((e) => e.id == 'e1');
      expect(updated.reversedByNo, reversal?.entryNo);
      expect(updated.canReverse, isFalse);
      expect(vm.state.entries, hasLength(2));
    });

    test('failed post is reported and leaves the list as it was', () async {
      final draft = entry('d1', status: EntryStatus.draft);
      repo.pageOne = [draft];
      repo.postResult = MyResponse.error('not balanced');
      await vm.load();

      expect(await vm.post(draft), isNull);
      expect(vm.response.status, ResponseStatus.ERROR);
      expect(vm.state.entries.single.isDraft, isTrue);
    });

    test('deleteDraft removes it', () async {
      final draft = entry('d1', status: EntryStatus.draft);
      repo.pageOne = [draft];
      await vm.load();

      expect(await vm.deleteDraft(draft), isTrue);
      expect(vm.state.entries, isEmpty);
    });
  });
}
