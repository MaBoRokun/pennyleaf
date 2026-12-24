import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/database_opener.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';

import '../support/app.dart';
import '../support/world.dart';

void main() {
  testWidgets('first launch asks one question and shows no sign-in', (
    tester,
  ) async {
    tester.useScreen(const Size(400, 900));
    await tester.start(TestApp());
    expect(find.text('Know where your money goes'), findsOneWidget);
    await tester.tapText('Your main currency');
    await tester.enterText(find.byType(TextField), 'uah');
    await tester.pumpAndSettle();
    await tester.tapOn(find.widgetWithText(ListTile, 'UAH'));
    await tester.tapText('Start');
    expect(find.text('Where is your money?'), findsOneWidget);

    await tester.tapText('Add account');
    await tester.enterField('Name', 'Wallet');
    await tester.enterField('Opening balance', '1 500,25');
    await tester.tapText('Save');
    expect(find.text('₴1,500.25'), findsWidgets);
    expect(find.text('Wallet'), findsOneWidget);
  });

  testWidgets('sample data never touches real data', (tester) async {
    tester.useScreen(const Size(400, 900));
    final app = TestApp();
    await app.prepareEmpty();
    await tester.start(app);
    ok(
      await tester.ledger.transactions.save(
        expense('mine', -100, accountId: 'cash', payee: 'Mine'),
      ),
    );
    await tester.open('/settings');
    await tester.tapText('Explore with sample data');
    expect(
      find.text('You are looking at sample data. It starts over every day.'),
      findsOneWidget,
    );
    expect(find.text('Main card'), findsWidgets);
    expect(app.preferences.value.session, SessionKind.sample);
    await tester.ledger.accounts.setArchived('card', archived: true);

    // Real data must not end up in the samples, which are replaced daily.
    await tester.open('/settings');
    await tester.reveal(find.text('Export to CSV'));
    expect(find.text('Backup'), findsNothing);
    expect(find.text('Import from CSV'), findsNothing);
    await tester.open('/');

    await tester.tapText('Use my own');
    expect(
      find.text('You are looking at sample data. It starts over every day.'),
      findsNothing,
    );
    final mine = await tester.ledger.transactions.list(
      const TransactionFilter(),
    );
    expect(mine.single.payee, 'Mine');
  });

  testWidgets('samples follow the language', (tester) async {
    tester.useScreen(const Size(400, 900));
    await tester.start(TestApp());
    await tester.tapText('Explore with sample data');
    expect(find.text('Main card'), findsWidgets);
    await tester.open('/settings');
    await tester.tapText('Українська');
    await tester.open('/');
    expect(find.text('Основна картка'), findsWidgets);
    expect(find.text('Main card'), findsNothing);
  });

  testWidgets('a lost key leads to recovery, not to deleted data', (
    tester,
  ) async {
    tester.useScreen(const Size(400, 900));
    final app = TestApp();
    app.databases.problem = DatabaseProblem.keyLost;
    await tester.start(app);
    expect(find.text('Your data cannot be opened'), findsOneWidget);
    expect(find.textContaining('key that protects'), findsOneWidget);

    await tester.tapText('Try again');
    expect(app.databases.setAsideCalled, isFalse);
    await tester.tapText('Start with an empty app');
    await tester.tapText('Cancel');
    expect(app.databases.setAsideCalled, isFalse);
    await tester.tapText('Start with an empty app');
    await tester.tapText('Start over');
    expect(app.databases.setAsideCalled, isTrue);
    expect(find.text('Know where your money goes'), findsOneWidget);
  });

  testWidgets('a problem that goes away does not cost anything', (
    tester,
  ) async {
    final app = TestApp();
    await app.prepareEmpty();
    app.databases.problem = DatabaseProblem.unreadable;
    await tester.start(app);
    app.databases.problem = null;
    await tester.tapText('Try again');
    expect(find.text('Cash'), findsWidgets);
  });
}
