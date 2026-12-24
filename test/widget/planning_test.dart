import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/domain/recurrence.dart';
import 'package:pennyleaf/ui/charts.dart';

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

  RecurringRule rent({bool automatic = false, String start = '2026-12-10'}) =>
      RecurringRule(
        id: 'rent',
        schedule: Schedule(frequency: Frequency.monthly, start: d(start)),
        template: expense(
          '',
          -90000,
          accountId: 'cash',
          payee: 'Rent',
          category: 'home',
        ),
        automatic: automatic,
        activeFrom: d(start),
      );

  group('budgets', () {
    testWidgets('create, see pace, edit and delete', (tester) async {
      await start(tester);
      ok(
        await tester.ledger.transactions.save(
          expense(
            '1',
            -80000,
            accountId: 'cash',
            category: 'cafes',
            date: '2026-12-05',
          ),
        ),
      );
      await tester.open('/plan');
      expect(find.text('No budgets yet'), findsOneWidget);
      await tester.tapText('Add budget');
      await tester.tapText('Save');
      expect(find.text('Enter an amount above zero.'), findsOneWidget);
      await tester.enterField('Limit per month', '1000');
      await tester.tapText('One category');
      await tester.tapOn(find.widgetWithText(ListTile, 'Food'));
      await tester.tapText('Save');
      expect(find.text('₴200.00 left'), findsOneWidget);
      expect(find.text('₴800.00 of ₴1,000.00'), findsOneWidget);
      expect(find.text('At this pace: ₴1,033.33'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      await tester.tapTooltip('Edit budget Food');
      await tester.enterField('Limit per month', '700');
      await tester.tapText('Carry over the difference');
      await tester.tapText('Save');
      expect(find.text('₴100.00 over'), findsOneWidget);
      await tester.tapText('Food');
      expect(find.text('Cafés and restaurants · Cash'), findsNothing);
      expect(find.text('Cafés and restaurants'), findsOneWidget);

      await tester.open('/plan');
      await tester.tapTooltip('Previous period');
      expect(find.text('There was no budget in this month.'), findsOneWidget);
      await tester.tapTooltip('Next period');
      await tester.tapTooltip('Edit budget Food');
      await tester.tapText('Delete budget');
      await tester.tapOn(find.widgetWithText(TextButton, 'Delete'));
      expect(find.text('No budgets yet'), findsOneWidget);
    });

    testWidgets('a second budget for a category is refused', (tester) async {
      await start(tester);
      for (var i = 0; i < 2; i++) {
        await tester.push('/budgets/new');
        await tester.enterField('Limit per month', '5');
        await tester.tapText('Save');
      }
      expect(find.textContaining('already has a budget'), findsOneWidget);
    });
  });

  group('recurring', () {
    testWidgets('waits for confirmation on the overview', (tester) async {
      await start(tester);
      ok(await tester.ledger.planning.saveRule(rent(start: '2026-11-10')));
      await tester.pumpAndSettle();
      expect(find.text('Waiting for you'), findsOneWidget);
      await tester.tapText('Skip');
      await tester.tapText('Add it');
      expect(find.text('Waiting for you'), findsNothing);
      expect(
        await tester.ledger.transactions.list(const TransactionFilter()),
        hasLength(1),
      );
    });

    testWidgets('one occurrence can differ from its rule', (tester) async {
      await start(tester);
      ok(await tester.ledger.planning.saveRule(rent(automatic: true)));
      await tester.pumpAndSettle();
      await tester.open('/plan');
      await tester.tapText('Recurring');
      await tester.tapText('Sunday, January 10');
      await tester.tapText('Edit only this one');
      await tester.typeAmount('<');
      await tester.typeAmount('<');
      await tester.typeAmount('<');
      await tester.typeAmount('<');
      await tester.typeAmount('5');
      await tester.tapText('Save');
      final changed = await tester.ledger.transactions.find('rent_2027-01-10');
      expect(changed!.minor, -90500);

      await tester.tapTooltip('Delete Rent');
      expect(
        find.textContaining('1 entry is dated in the future'),
        findsOneWidget,
      );
      await tester.tapText('Keep them');
      expect(await tester.ledger.planning.rules(), isEmpty);
      expect(
        await tester.ledger.transactions.find('rent_2027-01-10'),
        isNotNull,
      );
    });

    testWidgets('the whole rule can change', (tester) async {
      await start(tester);
      ok(await tester.ledger.planning.saveRule(rent(automatic: true)));
      await tester.push('/rules/rent');
      expect(find.text('Edit recurring entry'), findsOneWidget);
      await tester.tapText('Yearly');
      await tester.tapText('Save');
      final rule = (await tester.ledger.planning.rules()).single;
      expect(rule.schedule.frequency, Frequency.yearly);
      expect('${rule.activeFrom}', '2026-12-25');
    });

    testWidgets('an empty list offers to add a rule', (tester) async {
      await start(tester);
      await tester.open('/plan');
      await tester.tapText('Recurring');
      await tester.tapText('Add recurring entry');
      await tester.typeAmount('10');
      await tester.tapText('Gifts');
      await tester.tapText('Save');
      expect(await tester.ledger.planning.rules(), hasLength(1));
    });
  });

  group('reports', () {
    testWidgets('every slice, bar and point opens its entries', (tester) async {
      await start(tester);
      for (final t in [
        expense(
          '1',
          -7500,
          accountId: 'cash',
          category: 'cafes',
          payee: 'Bar',
          date: '2026-12-05',
        ),
        expense(
          '2',
          -2500,
          accountId: 'cash',
          category: 'home',
          payee: 'Nails',
          date: '2026-12-06',
        ),
        expense(
          '3',
          50000,
          accountId: 'cash',
          category: 'salary',
          payee: 'Work',
          kind: TransactionKind.income,
          date: '2026-11-06',
        ),
      ]) {
        ok(await tester.ledger.transactions.save(t));
      }
      await tester.open('/reports');
      expect(find.text('₴100.00'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(
        find.text('Nothing to compare with in the previous period'),
        findsOneWidget,
      );
      final donut = tester.getRect(find.byType(DonutChart));
      await tester.tapAt(donut.centerRight - const Offset(10, 0));
      await tester.pumpAndSettle();
      expect(find.text('Bar'), findsOneWidget);
      expect(find.text('Nails'), findsNothing);

      await tester.open('/reports');
      await tester.tapText('Home');
      expect(find.text('Nails'), findsOneWidget);
      expect(find.text('Bar'), findsNothing);

      await tester.open('/reports');
      await tester.reveal(find.byType(PairedBarChart));
      await tester.ensureVisible(find.byType(PairedBarChart));
      await tester.pumpAndSettle();
      final bars = tester.getRect(find.byType(PairedBarChart));
      await tester.tapAt(bars.centerRight - const Offset(80, 0));
      await tester.pumpAndSettle();
      expect(find.text('Work'), findsOneWidget);

      await tester.open('/reports');
      await tester.reveal(find.byType(LineChart));
      await tester.ensureVisible(find.byType(LineChart));
      await tester.pumpAndSettle();
      final line = tester.getRect(find.byType(LineChart));
      await tester.tapAt(line.centerRight - const Offset(10, 0));
      await tester.pumpAndSettle();
      expect(find.text('Bar'), findsOneWidget);
    });

    testWidgets('charts speak and have a table', (tester) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      ok(
        await tester.ledger.transactions.save(
          expense('1', -7500, accountId: 'cash', date: '2026-12-05'),
        ),
      );
      await tester.open('/reports');
      expect(
        find.bySemanticsLabel('Spending: ₴75.00. Food 100%'),
        findsOneWidget,
      );
      await tester.reveal(find.byType(PairedBarChart));
      expect(
        find.semantics.byLabel('December 2026: income ₴0.00, spending ₴75.00'),
        findsOneWidget,
      );
      await tester.tapText('Show as a table');
      expect(find.text('December 2026'), findsWidgets);
      semantics.dispose();
    });

    testWidgets('spans, empty periods and missing rates', (tester) async {
      await start(tester);
      ok(
        await tester.ledger.accounts.save(
          account('usd', currency: usd, name: 'Dollars'),
        ),
      );
      ok(
        await tester.ledger.transactions.save(
          expense('1', -7500, accountId: 'usd', date: '2026-12-05'),
        ),
      );
      ok(
        await tester.ledger.transactions.save(
          expense('2', -100, accountId: 'cash', date: '2026-12-05'),
        ),
      );
      await tester.open('/reports');
      expect(find.textContaining('exchange rate is missing'), findsOneWidget);
      expect(find.text('\$75.00'), findsWidgets);
      await tester.tapOn(find.textContaining('exchange rate is missing'));
      await tester.tapText('Add rate');
      await tester.enterText(find.byType(TextField), '0');
      await tester.tapText('Save');
      expect(find.textContaining('Enter a rate above zero'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '40');
      await tester.tapText('Valid from');
      await tester.tapText('1');
      await tester.tapText('OK');
      await tester.tapText('Save');
      expect(find.text('1 USD = 40 UAH'), findsOneWidget);
      await tester.open('/reports');
      expect(find.text('₴3,001.00'), findsWidgets);
      await tester.tapText('Year');
      expect(find.text('₴3,001.00'), findsWidgets);
      await tester.tapText('3 months');
      await tester.tapTooltip('Previous period');
      expect(
        find.text('No income or spending in this period.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('settings change the month, currency, theme and language', (
    tester,
  ) async {
    await start(tester);
    await tester.open('/settings');
    await tester.tapText('Start of the month');
    await tester.tapText('25');
    expect(find.text('Day 25'), findsOneWidget);
    await tester.tapText('Main currency');
    await tester.tapOn(find.widgetWithText(ListTile, 'EUR'));
    expect(find.text('EUR'), findsOneWidget);
    await tester.tapText('Dark');
    final context = tester.element(find.byType(Scaffold).last);
    expect(Theme.of(context).brightness, Brightness.dark);
    await tester.tapText('Українська');
    expect(find.text('Вигляд'), findsOneWidget);
    await tester.open('/');
    expect(find.textContaining('25 лист. – 24 груд. 2026'), findsOneWidget);
    // Money in another currency is never added up without a rate.
    expect(find.textContaining('Додайте курси'), findsOneWidget);
  });

  testWidgets('rates can be deleted and restored', (tester) async {
    await start(tester);
    ok(
      await tester.ledger.planning.saveRate(
        ExchangeRate(
          from: usd,
          to: uah,
          date: d('2026-12-01'),
          rate: Rate(4125, 2),
        ),
      ),
    );
    await tester.open('/rates');
    expect(find.text('1 USD = 41.25 UAH'), findsOneWidget);
    await tester.tapTooltip('Delete');
    expect(find.text('No exchange rates'), findsOneWidget);
    await tester.tapText('Undo');
    expect(find.text('1 USD = 41.25 UAH'), findsOneWidget);
  });
}
