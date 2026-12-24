import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';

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

  Future<void> add(WidgetTester tester, List<Transaction> all) async {
    for (final t in all) {
      ok(await tester.ledger.transactions.save(t));
    }
    await tester.pumpAndSettle();
  }

  Transaction coffee(
    String id,
    int minor, {
    String date = '2026-12-20',
    String payee = 'Coffee',
  }) => expense(id, minor, date: date, accountId: 'cash', payee: payee);

  group('entries', () {
    testWidgets('an empty list says what to do', (tester) async {
      await start(tester);
      await tester.open('/transactions');
      expect(find.text('No entries yet'), findsOneWidget);
      await tester.tapOn(find.widgetWithText(FilledButton, 'Add entry'));
      expect(find.text('Amount'), findsOneWidget);
    });

    testWidgets('search and filters narrow the list and can be cleared', (
      tester,
    ) async {
      await start(tester);
      await add(tester, [
        coffee('1', -500),
        coffee('2', -90000, payee: 'Laptop', date: '2026-12-24'),
        transfer('3', 'cash', 'card', 700, date: '2026-12-23'),
      ]);
      await tester.open('/transactions');
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Sunday, December 20'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'lap');
      await tester.pumpAndSettle(const Duration(milliseconds: 250));
      expect(find.text('Coffee'), findsNothing);
      expect(find.text('Laptop'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle(const Duration(milliseconds: 250));
      expect(find.text('Nothing found'), findsOneWidget);
      await tester.tapText('Clear');
      expect(find.text('Coffee'), findsOneWidget);

      await tester.tapTooltip('Filters');
      await tester.tapOn(find.widgetWithText(FilterChip, 'Expense'));
      await tester.enterField('Amount from', '100');
      // The add button of the screen below must not cover the sheet.
      expect(find.byTooltip('Add entry').hitTestable(), findsNothing);
      await tester.tapText('Show');
      expect(find.text('Coffee'), findsNothing);
      expect(find.text('Laptop'), findsOneWidget);
      await tester.tapTooltip('Filters, active');
      await tester.tapText('Clear');
      expect(find.text('Coffee'), findsOneWidget);
    });

    testWidgets('filters by account and category with subcategories', (
      tester,
    ) async {
      await start(tester);
      await add(tester, [
        expense('1', -5, accountId: 'cash', category: 'cafes', payee: 'Bar'),
        expense('2', -5, accountId: 'card', category: 'home', payee: 'Nails'),
      ]);
      await tester.open('/transactions');
      await tester.tapTooltip('Filters');
      await tester.tapText('Category');
      await tester.tapOn(find.widgetWithText(ListTile, 'Food'));
      await tester.tapText('Show');
      expect(find.text('Bar'), findsOneWidget);
      expect(find.text('Nails'), findsNothing);
      await tester.tapTooltip('Filters, active');
      await tester.tapTooltip('Clear');
      await tester.tapText('Account');
      await tester.tapOn(find.widgetWithText(ListTile, 'Card'));
      await tester.tapText('Show');
      expect(find.text('Bar'), findsNothing);
      expect(find.text('Nails'), findsOneWidget);
    });

    testWidgets('loads more while scrolling', (tester) async {
      await start(tester);
      await add(tester, [
        for (var i = 0; i < 130; i++)
          coffee(
            't$i',
            -100,
            payee: 'No $i',
            date: '2026-11-${1 + i % 28}'.replaceFirstMapped(
              RegExp(r'-(\d)$'),
              (m) => '-0${m[1]}',
            ),
          ),
      ]);
      await tester.open('/transactions');
      await tester.reveal(find.text('Sunday, November 1'));
      expect(find.text('Sunday, November 1'), findsOneWidget);
    });

    testWidgets('a filtered link ignores nonsense', (tester) async {
      await start(tester);
      await add(tester, [coffee('1', -500)]);
      await tester.open('/transactions/filtered?kind=x&from=1&to=2&title=All');
      expect(find.text('Coffee'), findsOneWidget);
      await tester.open('/no/such/page');
      expect(find.text('Total balance'), findsOneWidget);
    });
  });

  group('accounts', () {
    testWidgets('shows, corrects, archives and restores', (tester) async {
      await start(tester);
      await tester.tapText('Cash');
      expect(find.text('No entries on this account yet.'), findsOneWidget);
      await tester.tapText('Correct the balance');
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.tapText('Save');
      expect(find.text('Not an amount'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '250');
      await tester.tapText('Save');
      expect(find.text('Balance adjustment'), findsOneWidget);
      expect(
        await tester.ledger.accounts.all().then((a) => a.first.balance.minor),
        25000,
      );

      await tester.tapOn(find.byType(PopupMenuButton<VoidCallback>));
      await tester.tapText('Archive');
      await tester.open('/accounts');
      expect(find.text('Archived'), findsOneWidget);
    });

    testWidgets('a used account keeps its currency', (tester) async {
      await start(tester);
      await add(tester, [coffee('1', -500)]);
      await tester.push('/accounts/cash/edit');
      await tester.tapText('Currency');
      await tester.tapOn(find.widgetWithText(ListTile, 'USD'));
      await tester.tapText('Save');
      expect(find.textContaining('has 1 entry'), findsOneWidget);
      await tester.tapText('Currency');
      await tester.tapOn(find.widgetWithText(ListTile, 'UAH'));
      await tester.enterField('Opening balance', 'x');
      await tester.tapText('Save');
      expect(find.text('Not an amount'), findsOneWidget);
      await tester.enterField('Opening balance', '-10');
      await tester.tapText('Credit');
      await tester.tapText('Save');
      final a = (await tester.ledger.accounts.all()).first;
      expect((a.account.type, a.balance.minor), (AccountType.credit, -1500));
    });

    testWidgets('deleting asks what happens to the entries', (tester) async {
      await start(tester);
      await add(tester, [
        coffee('1', -500),
        transfer('2', 'cash', 'card', 700, date: '2026-12-23'),
      ]);
      await tester.push('/accounts/cash');
      await tester.tapOn(find.byType(PopupMenuButton<VoidCallback>));
      await tester.tapText('Delete');
      expect(find.textContaining('It has 2 entries'), findsOneWidget);
      await tester.tapText('Move them to another account');
      await tester.tapOn(find.widgetWithText(ListTile, 'Card'));
      final all = await tester.ledger.accounts.all();
      expect(all.single.balance.minor, -500);
      await tester.push('/accounts/card');
      await tester.tapOn(find.byType(PopupMenuButton<VoidCallback>));
      await tester.tapText('Delete');
      await tester.tapText('Delete them too');
      expect(await tester.ledger.accounts.all(), isEmpty);
      expect(find.text('Where is your money?'), findsOneWidget);
    });

    testWidgets('an empty account needs only a confirmation', (tester) async {
      await start(tester);
      await tester.push('/accounts/cash');
      await tester.tapOn(find.byType(PopupMenuButton<VoidCallback>));
      await tester.tapText('Delete');
      await tester.tapOn(find.widgetWithText(TextButton, 'Delete'));
      expect(await tester.ledger.accounts.all(), hasLength(1));
      await tester.open('/accounts/cash');
      expect(find.text('Nothing here'), findsOneWidget);
    });

    testWidgets('can be reordered', (tester) async {
      await start(tester);
      await tester.open('/accounts');
      final handle = find.byIcon(Icons.drag_handle).first;
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      final all = await tester.ledger.accounts.all();
      expect(all.map((a) => a.account.id), ['card', 'cash']);
    });
  });

  group('categories', () {
    testWidgets('create, move below another, delete', (tester) async {
      await start(tester);
      await tester.open('/categories');
      await tester.tapTooltip('Add category');
      await tester.tapText('Save');
      expect(find.text('Enter a name of up to 80 characters.'), findsOneWidget);
      await tester.enterField('Name', 'Books');
      await tester.tapOn(find.byType(DropdownMenu<String?>));
      await tester.tapOn(find.widgetWithText(MenuItemButton, 'Education'));
      await tester.tapText('Save');
      final books = tester.categories.values.firstWhere(
        (c) => c.name == 'Books',
      );
      expect(books.parentId, 'education');

      await tester.push('/categories/${books.id}');
      await tester.tapText('Delete');
      await tester.tapOn(find.widgetWithText(TextButton, 'Delete'));
      expect(tester.categories[books.id]!.deleted, isTrue);
    });

    testWidgets('a used category is merged instead of deleted', (tester) async {
      await start(tester);
      await add(tester, [
        expense('1', -5, accountId: 'cash', category: 'gifts'),
      ]);
      await tester.push('/categories/gifts');
      await tester.tapText('Delete');
      await tester.tapOn(find.widgetWithText(TextButton, 'Delete'));
      await tester.tapOn(find.widgetWithText(ListTile, 'Travel'));
      expect(find.textContaining('move to “Travel”'), findsOneWidget);
      await tester.tapOn(find.widgetWithText(TextButton, 'Merge into another'));
      final t = await tester.ledger.transactions.find('1');
      expect(t!.splits.single.categoryId, 'travel');
    });
  });

  testWidgets('the overview hides amounts everywhere', (tester) async {
    await start(tester);
    await add(tester, [coffee('1', -51234)]);
    expect(find.textContaining('512.34'), findsWidgets);
    await tester.tapTooltip('Hide amounts');
    expect(find.textContaining('512.34'), findsNothing);
    expect(app.privacy.hidden, isTrue);
    for (final path in ['/transactions', '/reports', '/accounts/cash']) {
      await tester.open(path);
      expect(find.textContaining('512'), findsNothing, reason: path);
    }
    await tester.open('/');
    await tester.tapTooltip('Show amounts');
    expect(find.textContaining('512.34'), findsWidgets);
    expect(
      await tester.ledger.transactions.list(const TransactionFilter()),
      hasLength(1),
    );
  });
}
