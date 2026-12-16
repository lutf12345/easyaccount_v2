import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/journal/journal_entry_form_page.dart';
import 'package:upsi_accounting/app/view/journal/journal_page.dart';
import 'package:upsi_accounting/app/view/journal/widgets/account_picker_field.dart';
import 'package:upsi_accounting/app/view/journal/widgets/journal_entry_card.dart';
import 'package:upsi_accounting/app/view/journal/widgets/journal_line_row.dart';
import 'package:upsi_accounting/app/view/widgets/alert_dialog.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/journal/journal_entry_form_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/journal/journal_view_model.dart';

import '../helpers/finders.dart';
import '../viewmodel/auth_and_company_view_model_test.dart' show FakeAuthRepository, FakeCompanyRepository;
import '../viewmodel/chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import '../viewmodel/journal_view_models_test.dart' show FakeJournalRepository, entry;

void _setSize(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<CompanyViewModel> _company(MemberRole role) async {
  final vm = CompanyViewModel(
    repository: FakeCompanyRepository()
      ..membership = MyResponse.complete(MembershipModel(
        company: const CompanyModel(id: 'c1', name: 'Kedai Ali'),
        role: role,
      )),
  );
  await vm.load();
  return vm;
}

/// Opens the form from a launcher route so popping it returns a result.
Future<FakeJournalRepository> _pumpForm(WidgetTester tester, {required void Function(JournalEntryModel?) onResult}) async {
  final repo = FakeJournalRepository();
  final company = await _company(MemberRole.owner);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: company),
      ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
    ],
    child: App(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                final result = await Navigator.of(context).push<JournalEntryModel>(MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider(
                    create: (_) => JournalEntryFormViewModel(
                      companyId: 'c1',
                      accountRepository: FakeAccountRepository(),
                      journalRepository: repo,
                    ),
                    child: const JournalEntryFormPage(),
                  ),
                ));
                onResult(result);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _pickAccount(WidgetTester tester, int row, String name) async {
  final picker = find.descendant(
    of: find.descendant(of: find.byType(JournalLineRow).at(row), matching: find.byType(AccountPickerField)),
    matching: find.byType(InkWell),
  );
  await tester.ensureVisible(picker);
  await tester.pumpAndSettle();
  await tester.tap(picker);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

Future<void> _amount(WidgetTester tester, int row, String side, String value) async {
  final field = find.descendant(of: find.byType(JournalLineRow).at(row), matching: textFieldTitled(side));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
}

void main() {
  for (final (name, size) in [('phone', const Size(390, 844)), ('tablet', const Size(1180, 820))]) {
    testWidgets('write, balance and post an entry on $name', (tester) async {
      _setSize(tester, size);
      JournalEntryModel? result;
      final repo = await _pumpForm(tester, onResult: (r) => result = r);

      expect(find.byType(JournalLineRow), findsNWidgets(2));
      expect(find.text('Add a description to post.'), findsOneWidget);

      await tester.enterText(textFieldTitled('Description'), 'Paid creditor');
      await _pickAccount(tester, 0, 'Accounts Payable');
      await _amount(tester, 0, 'Debit', '1,500');
      await _pickAccount(tester, 1, 'Cash in Hand');
      await _amount(tester, 1, 'Credit', '1000');
      await tester.pump();
      expect(find.text('Out of balance by 500.00'), findsOneWidget);

      await _amount(tester, 1, 'Credit', '1500.00');
      await tester.pump();
      expect(find.text('Balanced'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Post'));
      await tester.pumpAndSettle();
      expect(find.text('Post this entry?'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(AppAlertDialog), matching: find.text('Post')));
      await tester.pumpAndSettle();

      expect(repo.lastPost, isTrue);
      expect(repo.lastDraft?.lines.map((l) => (l.debit, l.credit)), [(150000, 0), (0, 150000)]);
      expect(result?.entryNo, isNotNull);
      expect(find.byType(JournalEntryFormPage), findsNothing);
    });
  }

  testWidgets('journal list shows entries in journal format with actions by role', (tester) async {
    _setSize(tester, const Size(390, 844));
    final repo = FakeJournalRepository()
      ..pageOne = [
        entry('d1', status: EntryStatus.draft, date: DateTime(2026, 11, 3)),
        entry('p1', no: 1, date: DateTime(2026, 11, 2)),
      ];

    Future<void> pump(MemberRole role) async {
      final company = await _company(role);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: company),
          ChangeNotifierProvider(create: (_) => JournalViewModel(companyId: () => 'c1', repository: repo)),
          ChangeNotifierProvider(create: (_) => AuthViewModel(repository: FakeAuthRepository())),
        ],
        child: const App(home: JournalPage()),
      ));
      await tester.pumpAndSettle();
    }

    await pump(MemberRole.owner);
    expect(find.byType(JournalEntryCard), findsNWidgets(2));
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('JE-0001'), findsOneWidget);
    expect(find.text('10.00'), findsNWidgets(8)); // per card: debit, credit, two totals
    expect(find.text('New entry'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Owner: draft menu offers Post
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('Post'), findsOneWidget);
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AppAlertDialog), matching: find.text('Post')));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsNothing);
    expect(find.textContaining('Posted as JE-'), findsOneWidget);

    await pump(MemberRole.viewer);
    expect(find.text('New entry'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });
}
