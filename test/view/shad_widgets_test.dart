import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:upsi_accounting/app/view/app.dart';
import 'package:upsi_accounting/app/view/widgets/alert_dialog.dart';
import 'package:upsi_accounting/app/view/widgets/app_menu.dart';
import 'package:upsi_accounting/app/view/widgets/app_select.dart';
import 'package:upsi_accounting/app/view/widgets/app_toggles.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(820, 1180);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(App(home: Scaffold(body: Center(child: child))));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('select shows the value and reports a pick', (tester) async {
    String? picked;
    await _pump(
      tester,
      SizedBox(
        width: 300,
        child: AppSelect<String>(
          value: 'a',
          options: const ['a', 'b'],
          labelOf: (v) => 'Option $v',
          onChanged: (v) => picked = v,
        ),
      ),
    );
    expect(find.text('Option a'), findsOneWidget);

    await tester.tap(find.text('Option a'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Option b').last);
    await tester.pumpAndSettle();
    expect(picked, 'b');
  });

  testWidgets('long select lists search in a dialog that clears the keyboard', (tester) async {
    int? picked;
    await _pump(
      tester,
      SizedBox(
        width: 300,
        child: AppSelect<int>(
          value: null,
          placeholder: 'Pick one',
          options: [for (var i = 0; i < 12; i++) i],
          labelOf: (i) => 'Account $i',
          onChanged: (v) => picked = v,
        ),
      ),
    );
    await tester.tap(find.text('Pick one'));
    await tester.pumpAndSettle();
    expect(find.byType(ShadDialog), findsOneWidget);

    // One close button, level with the search box, and it closes the dialog.
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(
      tester.getCenter(find.byIcon(Icons.close)).dy,
      moreOrLessEquals(tester.getCenter(find.byType(ShadInput)).dy, epsilon: 1),
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(ShadDialog), findsNothing);
    expect(picked, isNull);
    await tester.tap(find.text('Pick one'));
    await tester.pumpAndSettle();

    // With the keyboard up, the search box and results stay above it.
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.enterText(find.byType(EditableText).last, '11');
    await tester.pumpAndSettle();
    expect(find.text('Account 3'), findsNothing);
    final keyboardTop = tester.view.physicalSize.height - 600;
    expect(tester.getBottomLeft(find.byType(EditableText).last).dy, lessThan(keyboardTop));
    expect(tester.getBottomLeft(find.text('Account 11')).dy, lessThan(keyboardTop));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Account 11'));
    await tester.pumpAndSettle();
    expect(picked, 11);
    expect(find.byType(ShadDialog), findsNothing);
  });

  testWidgets('select lays out inside a dialog', (tester) async {
    await _pump(
      tester,
      AppAlertDialog(
        title: 'Dialog',
        content: AppSelect<String>(
          value: 'a',
          options: const ['a'],
          labelOf: (v) => v,
          onChanged: (_) {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('menu opens from the trigger and reports the item', (tester) async {
    String? chosen;
    await _pump(
      tester,
      AppMenu<String>(
        onSelected: (v) => chosen = v,
        items: const [AppMenuItem('edit', 'Edit'), AppMenuItem('delete', 'Delete', destructive: true)],
      ),
    );
    expect(find.text('Edit'), findsNothing);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(chosen, 'delete');
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('switch tile toggles from its row and disables without onChanged', (tester) async {
    var value = false;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(mainAxisSize: MainAxisSize.min, children: [
          AppSwitchTile(title: 'Active', value: value, onChanged: (v) => setState(() => value = v)),
          const AppSwitchTile(title: 'Locked', value: false, onChanged: null),
        ]),
      ),
    );
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    await tester.tap(find.text('Locked'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
