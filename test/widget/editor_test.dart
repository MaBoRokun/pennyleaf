import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/recurrence.dart';
import 'package:pennyleaf/features/transactions/editor_state.dart';
import 'package:pennyleaf/features/transactions/keypad.dart';

import '../support/app.dart';
import '../support/world.dart';

void main() {
  late TestApp app;

  Future<void> start(WidgetTester tester) async {
    tester.useScreen(const Size(400, 900));
    app = TestApp();
    await app.prepareEmpty();
    await tester.start(app);
  }

  Future<List<Transaction>> saved(WidgetTester tester) =>
      tester.ledger.transactions.list(const TransactionFilter());

  testWidgets('an expense takes two taps after the amount', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.typeAmount('12.5');
    await tester.tapText('Food');
    await tester.tapText('Save');

    final t = (await saved(tester)).single;
    expect(
      (t.kind, t.minor, t.accountId),
      (TransactionKind.expense, -1250, 'cash'),
    );
    expect(t.splits, [(categoryId: 'food', minor: -1250)]);
    expect(t.date, app.today);
    expect(find.text('Overview'), findsWidgets);
    expect(find.text('\u2212₴12.50'), findsWidgets);
  });

  testWidgets('subcategories appear next to their category', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.typeAmount('3');
    await tester.tapText('Food');
    expect(find.text('Groceries').hitTestable(), findsOneWidget);
    await tester.tapText('Groceries');
    await tester.tapText('Save');
    expect((await saved(tester)).single.splits.single.categoryId, 'groceries');
  });

  testWidgets('a double tap on Save creates one entry', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.typeAmount('5');
    await tester.tapText('Food');
    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(await saved(tester), hasLength(1));
  });

  testWidgets('calculates and shows the result', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.typeAmount('2+3×4');
    expect(find.text('= \u2212₴14.00'), findsOneWidget);
    await tester.typeAmount('÷0');
    expect(find.text('= Cannot divide by zero'), findsOneWidget);
    await tester.typeAmount('<<');
    await tester.tapText('Food');
    await tester.tapText('Save');
    expect((await saved(tester)).single.minor, -1400);
  });

  testWidgets('explains what is missing and keeps the input', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.tapText('Save');
    expect(find.text('Enter an amount other than zero.'), findsOneWidget);
    await tester.typeAmount('5');
    await tester.tapText('Save');
    expect(find.text('Choose a category.'), findsOneWidget);
    expect(find.text('\u2212₴5'), findsOneWidget);
    expect(await saved(tester), isEmpty);
  });

  testWidgets('unsaved input survives the end of the process', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.typeAmount('42');
    await tester.tapText('Home');
    await tester.enterField('Payee', 'Landlord');

    // The process is killed: no callbacks, a new app over the same files.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app.build());
    await tester.pumpAndSettle();

    expect(find.text('You have an unsaved entry.'), findsOneWidget);
    await tester.tapText('Continue');
    expect(find.text('Your unsaved entry is back.'), findsOneWidget);
    await tester.reveal(find.text('Landlord'));
    expect(find.text('Landlord'), findsOneWidget);
    await tester.tapText('Save');
    expect((await saved(tester)).single.minor, -4200);
    expect(find.text('You have an unsaved entry.'), findsNothing);
  });

  test('a draft keeps every field', () {
    final state = EditorState(
      id: 'x',
      isNew: false,
      kind: TransactionKind.expense,
      date: d('2026-02-28'),
      amountText: '10+5',
      receivedText: '3',
      accountId: 'cash',
      toAccountId: 'card',
      splits: const [
        (categoryId: 'food', minor: -1000),
        (categoryId: 'home', minor: -500),
      ],
      refund: true,
      payee: 'Shop',
      note: 'Line 1\nLine 2',
      tags: const ['a', 'b'],
      ruleId: 'rule',
      createdAt: 7,
      repeat: RepeatInput(
        frequency: Frequency.weekly,
        interval: 2,
        until: d('2027-01-31'),
        count: 9,
        automatic: false,
      ),
    );
    final restored = EditorState.fromDraft(
      jsonDecode(jsonEncode(state.toDraft())) as Map<String, Object?>,
    );
    Object fields(EditorState s) => (
      (s.id, s.isNew, s.kind, s.date, s.amountText, s.receivedText),
      (s.accountId, s.toAccountId, s.categoryId, '${s.splits}', s.refund),
      (s.payee, s.note, '${s.tags}', s.ruleId, s.createdAt),
      (s.repeat?.frequency, s.repeat?.interval, s.repeat?.until),
      (s.repeat?.count, s.repeat?.automatic),
    );
    expect(fields(restored), fields(state));
    expect((restored.changed, restored.restored), (true, true));
  });

  testWidgets('choosing the receiver as the sender swaps them', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.tapText('Transfer');
    await tester.typeAmount('5');
    await tester.tapText('Where to?');
    await tester.tapText('Card');
    await tester.tapText('Cash');
    await tester.tapOn(find.widgetWithText(ListTile, 'Card').last);
    await tester.tapText('Save');
    final t = (await saved(tester)).single;
    expect((t.accountId, t.toAccountId), ('card', 'cash'));
  });

  testWidgets('leaving asks first and then forgets the input', (tester) async {
    await start(tester);
    await tester.tapTooltip('Add entry');
    await tester.typeAmount('7');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tapText('Cancel');
    expect(find.text('\u2212₴7'), findsOneWidget);
    await tester.tapTooltip('Close');
    await tester.tapText('Discard');
    expect(find.text('You have an unsaved entry.'), findsNothing);
    await tester.tapTooltip('Add entry');
    expect(find.text('\u2212₴0'), findsOneWidget);
  });

  testWidgets('transfers between currencies keep both amounts', (tester) async {
    await start(tester);
    ok(
      await tester.ledger.accounts.save(
        account('usd', currency: usd, name: 'Dollars'),
      ),
    );
    await tester.push('/transaction/new');
    await tester.tapText('Transfer');
    await tester.typeAmount('4100');
    await tester.tapText('Where to?');
    await tester.tapText('Dollars');
    await tester.tapText('They receive');
    await tester.typeAmount('99.5');
    await tester.tapText('Save');
    final t = (await saved(tester)).single;
    expect((t.minor, t.toMinor), (-410000, 9950));
  });

  testWidgets('a transfer cannot go to its own account', (tester) async {
    await start(tester);
    await tester.push('/transaction/new');
    await tester.tapText('Transfer');
    await tester.typeAmount('10');
    await tester.tapText('Where to?');
    await tester.tapText('Cash');
    await tester.tapText('Save');
    expect(find.text('Choose two different accounts.'), findsOneWidget);
    await tester.tapTooltip('To account');
    await tester.tapText('Card');
    await tester.tapTooltip('Swap accounts');
    await tester.tapText('Save');
    final t = (await saved(tester)).single;
    expect((t.accountId, t.toAccountId), ('card', 'cash'));
  });

  testWidgets('parts of a split can be added and removed', (tester) async {
    await start(tester);
    await tester.push('/transaction/new');
    await tester.typeAmount('90');
    await tester.tapText('Food');
    await tester.tapText('Split');
    final amounts = find.widgetWithText(TextField, 'Amount');
    Future<void> choose(String category) async {
      await tester.tapText('Choose');
      await tester.tapText(category);
    }

    await tester.enterText(amounts.first, '50');
    await choose('Home');
    await tester.enterText(amounts.last, '30');
    await tester.pumpAndSettle();
    // A new part starts with what is left.
    await tester.tapText('Add a part');
    await choose('Gifts');
    expect(find.text('The parts match the total.'), findsOneWidget);
    await tester.tapOn(find.byTooltip('Remove this part').first);
    expect(amounts, findsNWidgets(2));
    expect(find.text('Left to divide: ₴50.00'), findsOneWidget);
    await tester.enterText(amounts.first, '80');
    await tester.pumpAndSettle();
    await tester.tapText('Done');
    await tester.tapText('Save');
    expect((await saved(tester)).single.splits, [
      (categoryId: 'home', minor: -8000),
      (categoryId: 'gifts', minor: -1000),
    ]);
  });

  testWidgets('splits must add up, and follow a changed total', (tester) async {
    await start(tester);
    await tester.push('/transaction/new');
    await tester.tapText('Split');
    expect(find.text('Enter the total first.'), findsOneWidget);
    await tester.typeAmount('100');
    await tester.tapText('Food');
    await tester.tapText('Split');
    expect(find.text('Total: ₴100.00'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount').first,
      '75',
    );
    await tester.pump();
    expect(find.text('Left to divide: ₴25.00'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Done'))
          .onPressed,
      isNull,
    );
    await tester.tapText('Choose');
    await tester.tapText('Gifts');
    await tester.tapText('Put the rest here');
    expect(find.text('The parts match the total.'), findsOneWidget);
    await tester.tapText('Done');
    await tester.typeAmount('0');
    expect(find.text('\u2212₴750.00'), findsOneWidget);
    await tester.tapText('Save');
    expect((await saved(tester)).single.splits, [
      (categoryId: 'food', minor: -75000),
      (categoryId: 'gifts', minor: -25000),
    ]);
  });

  testWidgets('edit, duplicate, delete and undo', (tester) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense(
          't',
          -100,
          accountId: 'cash',
          payee: 'Kiosk',
          date: '2026-12-01',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapText('Kiosk');
    expect(find.text('Edit entry'), findsOneWidget);
    await tester.tapText('Refund');
    await tester.enterField('Note', 'Broken');
    await tester.enterField('Tags', 'home, home; tools,');
    await tester.tapText('Save');
    var t = (await saved(tester)).single;
    expect((t.minor, t.note), (100, 'Broken'));
    expect(t.tags, ['home', 'tools']);

    await tester.tapText('Kiosk');
    await tester.tapTooltip('Duplicate');
    await tester.tapText('Save');
    expect(await saved(tester), hasLength(2));
    t = (await saved(tester)).first;
    expect((t.id == 't', t.date), (false, app.today));

    await tester.push('/transaction/t');
    await tester.tapTooltip('Delete');
    expect(await saved(tester), hasLength(1));
    await tester.tapText('Undo');
    expect(await saved(tester), hasLength(2));
  });

  testWidgets('a failed deletion is not reported as done', (tester) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense('t', -100, accountId: 'cash', payee: 'Kiosk'),
      ),
    );
    await tester.push('/transaction/t');
    await tester.ledger.store.db.customStatement(
      'CREATE TRIGGER full BEFORE UPDATE ON transactions '
      "BEGIN SELECT RAISE(ABORT, 'no'); END",
    );
    await tester.tapTooltip('Delete');
    expect(find.text('Entry deleted'), findsNothing);
    expect(find.textContaining('Something went wrong'), findsOneWidget);
    expect(find.text('Edit entry'), findsOneWidget);
  });

  testWidgets('a key without effect is not an unsaved change', (tester) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense('t', -12345, accountId: 'cash', payee: 'Kiosk'),
      ),
    );
    await tester.push('/transaction/t');
    await tester.typeAmount('9');
    await tester.tapTooltip('Close');
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('You have an unsaved entry.'), findsNothing);
  });

  testWidgets('pastes an amount with spaces, comma and sign', (tester) async {
    await start(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': '1 234,50 ₴'} : null,
    );
    await tester.push('/transaction/new');
    await tester.longPress(find.text('\u2212₴0'));
    await tester.pumpAndSettle();
    expect(find.text('\u2212₴1234.50'), findsOneWidget);
  });

  testWidgets('a repeated entry becomes a rule', (tester) async {
    await start(tester);
    await tester.push('/transaction/new');
    await tester.typeAmount('300');
    await tester.tapText('Food');
    await tester.tapText('Repeat');
    await tester.tapText('Weekly');
    await tester.tapTooltip('More');
    expect(find.text('Every 2 weeks'), findsOneWidget);
    await tester.tapText('A number of times');
    expect(find.text('12 times'), findsOneWidget);
    await tester.tapText('Add automatically');
    await tester.tapText('Save');
    final rule = (await tester.ledger.planning.rules()).single;
    expect(
      (rule.schedule.interval, rule.schedule.count, rule.automatic),
      (2, 12, false),
    );
    // The first one was just entered, so it does not wait for confirmation.
    expect((await saved(tester)).single.ruleId, rule.id);
  });

  testWidgets('at 200% text the keypad stays next to the amount', (
    tester,
  ) async {
    await start(tester);
    tester.useScreen(const Size(360, 640), textScale: 2);
    await tester.push('/transaction/new');
    final amount = tester.getRect(find.text('\u2212₴0'));
    final keypad = tester.getRect(find.byType(AmountKeypad));
    expect(keypad.top - amount.bottom, lessThan(40));
    expect(find.text('Save').hitTestable(), findsOneWidget);
    await tester.typeAmount('5');
    await tester.tapText('Food');
    await tester.tapText('Save');
    expect(await saved(tester), hasLength(1));
  });

  testWidgets('rotation and split screen keep the input', (tester) async {
    await start(tester);
    await tester.push('/transaction/new');
    await tester.typeAmount('42');
    await tester.enterField('Note', 'kept');
    for (final size in const [Size(900, 400), Size(400, 420), Size(400, 900)]) {
      tester.view.physicalSize = size * 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.reveal(find.text('\u2212₴42'));
      expect(find.text('\u2212₴42'), findsOneWidget);
      await tester.reveal(find.text('kept'));
      expect(find.text('kept'), findsOneWidget);
    }
  });

  testWidgets('the iOS back swipe cannot lose input', (tester) async {
    await start(tester);
    await tester.push('/transaction/new');
    await tester.typeAmount('42');
    await tester.dragFrom(const Offset(2, 300), const Offset(350, 0));
    await tester.pumpAndSettle();
    expect(find.text('\u2212₴42'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a deleted entry shows a clear message', (tester) async {
    await start(tester);
    await tester.open('/transaction/nope');
    expect(find.text('Nothing here'), findsOneWidget);
  });
}
