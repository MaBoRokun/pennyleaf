import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';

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

  Future<int> count(WidgetTester tester) async =>
      (await tester.ledger.transactions.list(const TransactionFilter())).length;

  Future<void> import(WidgetTester tester, String text) async {
    app.files.toPick = utf8.encode(text);
    await tester.push('/settings/import');
    await tester.tapText('Choose a file');
  }

  testWidgets('import asks about ambiguous dates and shows a preview', (
    tester,
  ) async {
    await start(tester);
    await import(
      tester,
      'Date,Amount,Payee,Category\n'
      '03/04/2026,-12.50,Bakery,Bread\n'
      '05/06/2026,abc,Broken,Food\n',
    );
    await tester.reveal(find.textContaining('more than one way'));
    expect(find.textContaining('more than one way'), findsOneWidget);
    expect(find.text('Preview'), findsNothing);
    await tester.tapText('Day, month, year');
    await tester.reveal(find.text('Import 1 entry'));
    expect(find.text('1 new entry'), findsOneWidget);
    expect(find.text('New categories: Bread'), findsOneWidget);
    expect(find.textContaining('They start at zero'), findsNothing);
    expect(find.text('Line 3: the amount is not readable'), findsOneWidget);
    expect(find.text('Apr 3, 2026 · Bread · Cash'), findsOneWidget);
    expect(await count(tester), 0);
    await tester.tapText('Import 1 entry');
    expect(find.text('1 entry imported'), findsOneWidget);
    expect(await count(tester), 1);
    await tester.tapText('Done');
    expect(find.text('Bakery'), findsOneWidget);
  });

  testWidgets('import can be remapped and duplicates can be included', (
    tester,
  ) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense(
          '1',
          -500,
          date: '2026-04-03',
          accountId: 'cash',
          payee: 'Shop',
        ),
      ),
    );
    await import(tester, '2026-04-03;5,00;Shop\n2026-04-04;1 000,00;Shop\n');
    await tester.reveal(find.textContaining('Choose the columns'));
    Future<void> choose(String field, String column) async {
      await tester.tapOn(
        find.ancestor(
          of: find.text(field),
          matching: find.byType(DropdownMenu<int?>),
        ),
      );
      await tester.tapOn(find.widgetWithText(MenuItemButton, column));
    }

    await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await choose('Date', 'Column 1: 2026-04-03');
    await choose('Amount', 'Column 2: 5,00');
    await choose('Payee', 'Column 3: Shop');
    await tester.tapText('Comma before decimals');
    await tester.tapText('Positive amounts are spending');
    await tester.reveal(find.text('Import 1 entry'));
    expect(find.text('Import 1 duplicate too'), findsOneWidget);
    await tester.tapText('Import 1 duplicate too');
    await tester.tapText('Import 2 entries');
    expect(await count(tester), 3);
  });

  testWidgets('says that new accounts start at zero', (tester) async {
    await start(tester);
    await import(tester, 'Date,Amount,Account\n2026-04-30,-12.50,Bank\n');
    await tester.reveal(find.text('New accounts: Bank'));
    expect(find.textContaining('They start at zero'), findsOneWidget);
  });

  testWidgets('an unreadable file is explained', (tester) async {
    await start(tester);
    await import(tester, '');
    expect(find.textContaining('empty or not a table'), findsOneWidget);
  });

  testWidgets('the own CSV export can be saved and imported again', (
    tester,
  ) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense(
          '1',
          -500,
          date: '2026-04-03',
          accountId: 'cash',
          payee: 'Shop',
        ),
      ),
    );
    await tester.open('/settings');
    await tester.tapText('Export to CSV');
    await tester.tapText('Save to a file');
    expect(find.text('Saved pennyleaf-2026-12-24.csv'), findsOneWidget);
    await tester.tapText('Export to CSV');
    await tester.tapText('Share');
    expect(app.files.saved.keys, [
      'pennyleaf-2026-12-24.csv',
      'shared pennyleaf-2026-12-24.csv',
    ]);

    app.files.toPick = app.files.saved.values.first;
    await tester.push('/settings/import');
    await tester.tapText('Choose a file');
    expect(find.textContaining('made by Pennyleaf'), findsOneWidget);
    expect(find.text('Import 1 duplicate too'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('a file that cannot be written is reported', (tester) async {
    await start(tester);
    app.files.full = true;
    await tester.open('/settings');
    await tester.tapText('Export to CSV');
    await tester.tapText('Save to a file');
    expect(find.textContaining('could not be written'), findsOneWidget);
    expect(find.textContaining('Saved '), findsNothing);
  });

  testWidgets('backup needs a good password and restores everything', (
    tester,
  ) async {
    await start(tester);
    ok(
      await tester.ledger.transactions.save(
        expense('1', -500, accountId: 'cash', payee: 'Shop'),
      ),
    );
    await tester.open('/settings/backup');
    await tester.tapText('Create a backup');
    expect(find.textContaining('It cannot be reset'), findsOneWidget);
    Future<void> password(String first, String second) async {
      await tester.enterText(find.byType(TextField).first, first);
      await tester.enterText(find.byType(TextField).last, second);
      await tester.tapText('Continue');
    }

    await password('short', 'short');
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    await password('long enough', 'long enouch');
    expect(find.text('The passwords are different.'), findsOneWidget);
    await tester.tapTooltip('Show password');
    await password('long enough', 'long enough');

    // Nobody leaves or starts it twice while it takes long.
    final work = Completer<void>();
    app.backgroundWork = work.future;
    await tester.tap(find.text('Save to a file'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Preparing the file…'), findsOneWidget);
    await tester.tap(find.text('Create a backup'), warnIfMissed: false);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Preparing the file…'), findsOneWidget);
    expect(find.text('Create a backup'), findsOneWidget);
    expect(app.files.saved, isEmpty);
    work.complete();
    await tester.pumpAndSettle();
    expect(find.text('Preparing the file…'), findsNothing);
    expect(app.files.saved.keys.single, endsWith('.pennyleaf'));

    ok(await tester.ledger.transactions.delete('1'));
    app.files.toPick = app.files.saved.values.single;
    Future<void> restore(String text) async {
      await tester.tapText('Restore');
      await tester.enterText(find.byType(TextField), text);
      await tester.tapText('Continue');
      await tester.tapOn(find.widgetWithText(TextButton, 'Restore'));
    }

    await restore('wrong password');
    expect(find.textContaining('password is wrong'), findsOneWidget);
    expect(await count(tester), 0);
    await restore('long enough');
    expect(find.text('Your data is restored.'), findsOneWidget);
    expect(await count(tester), 1);
  });
}
