import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/app/reminder_service.dart';
import 'package:pennyleaf/data/preferences.dart';
import 'package:pennyleaf/data/repositories/planning_repository.dart';
import 'package:pennyleaf/domain/budget.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/recurrence.dart';
import 'package:pennyleaf/l10n/l10n.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../support/app.dart';
import '../support/world.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  RecurringRule rule(
    String id, {
    Frequency frequency = Frequency.monthly,
    String payee = 'Rent',
  }) => RecurringRule(
    id: id,
    schedule: Schedule(frequency: frequency, start: d('2026-12-20')),
    template: expense('', -100, accountId: 'cash', payee: payee),
    automatic: false,
    activeFrom: d('2026-12-20'),
  );

  test('plans the nearest days, one reminder per day, at most 60', () {
    final daily = rule('a', frequency: Frequency.daily);
    final reminders = planRecurringReminders(
      [
        for (var i = 99; i >= 0; i--)
          (rule: daily, date: d('2026-12-24').addDays(i)),
        (rule: rule('b', payee: 'Phone'), date: d('2026-12-25')),
      ],
      now: DateTime(2026, 12, 24, 12),
      l10n: l10n,
      private: false,
      describe: (t) => t.payee,
    );
    expect(reminders, hasLength(maxScheduledReminders));
    // Today at nine has passed already.
    expect(reminders.first.at, DateTime(2026, 12, 25, 9));
    expect(reminders.first.title, '2 recurring entries are due today');
    expect(reminders.first.body, 'Rent, Phone');
    expect(reminders.map((r) => r.id).toSet(), hasLength(60));
  });

  test('says nothing private while amounts are hidden', () {
    final reminders = planRecurringReminders(
      [(rule: rule('a'), date: d('2026-12-25'))],
      now: DateTime(2026, 12, 24),
      l10n: l10n,
      private: true,
      describe: (t) => t.payee,
    );
    expect(reminders.single.body, isNot(contains('Rent')));
  });

  test('each budget threshold notifies once per month', () {
    final december = budgetPeriod(d('2026-12-24'), 1);
    BudgetView view(int spent) => BudgetView(
      budget: const Budget(id: 'b', currencyCode: 'UAH', limits: []),
      currency: uah,
      unconverted: const {},
      status: BudgetStatus(limit: 100, carried: 0, spent: spent, projected: 0),
    );
    var sent = <String>['b|2026-11-01|over'];
    List<String> run(int spent, {bool private = false}) {
      final plan = planBudgetAlerts(
        [view(spent)],
        period: december,
        sent: sent,
        l10n: l10n,
        private: private,
        nameOf: (_) => 'Food',
      );
      sent = plan.sent;
      return [for (final r in plan.reminders) '${r.title}: ${r.body}'];
    }

    expect(run(79), isEmpty);
    expect(run(80), ['Food: 80% of the budget is used.']);
    expect(run(90), isEmpty);
    expect(run(100, private: true), ['A budget: The budget is used up.']);
    expect(run(85), isEmpty, reason: 'back below 100% is not news');
    expect(sent, everyElement(contains('2026-12-01')));
  });

  test('old and new names of a time zone are known', () {
    zones.initializeTimeZones();
    for (final name in ['Europe/Kiev', 'Europe/Kyiv', 'America/New_York']) {
      expect(tz.timeZoneDatabase.locations, contains(name));
    }
  });

  testWidgets('asks for permission only when a reminder is turned on', (
    tester,
  ) async {
    tester.useScreen(const Size(400, 900));
    final app = TestApp();
    await app.prepareEmpty();
    app.reminders.allowed = false;
    await tester.start(app);
    ok(await tester.ledger.planning.saveRule(rule('r')));
    await tester.open('/settings');
    expect(app.reminders.asked, 0);
    await tester.tapText('Upcoming recurring entries');
    expect(app.reminders.asked, 1);
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    expect(app.preferences.value.recurringReminders, isFalse);

    app.reminders.allowed = true;
    await tester.tapText('Upcoming recurring entries');
    expect(app.preferences.value.recurringReminders, isTrue);
    expect(app.reminders.scheduled.single.at, DateTime(2027, 1, 20, 9));

    // Revoked in the system settings: nothing stays scheduled.
    app.reminders.allowed = false;
    ok(await tester.ledger.planning.deleteRule('r', deleteFuture: false));
    ok(await tester.ledger.planning.saveRule(rule('s')));
    await tester.pumpAndSettle();
    expect(app.reminders.scheduled, isEmpty);
  });

  testWidgets('a budget alert appears when spending crosses 80%', (
    tester,
  ) async {
    final app = TestApp(preferences: const Preferences(budgetReminders: true));
    await app.prepareEmpty();
    await tester.start(app);
    ok(
      await tester.ledger.planning.saveBudget(
        id: null,
        categoryId: 'food',
        currency: uah,
        rollover: false,
        period: budgetPeriod(app.today, 1),
        minor: 10000,
      ),
    );
    await tester.pumpAndSettle();
    expect(app.reminders.shown, isEmpty);
    ok(
      await tester.ledger.transactions.save(
        expense('1', -8000, accountId: 'cash', date: '2026-12-24'),
      ),
    );
    await tester.pumpAndSettle();
    expect(app.reminders.shown.single.title, 'Food');
    ok(
      await tester.ledger.transactions.save(
        expense('2', -100, accountId: 'cash', date: '2026-12-24'),
      ),
    );
    await tester.pumpAndSettle();
    expect(app.reminders.shown, hasLength(1));
  });

  testWidgets('a rule that arrives from elsewhere works at once', (
    tester,
  ) async {
    final app = TestApp();
    await app.prepareEmpty();
    await tester.start(app);
    await tester.ledger.store.write(
      RecurringRule(
        id: 'r',
        schedule: Schedule(frequency: Frequency.daily, start: d('2026-12-24')),
        template: expense('', -100, accountId: 'cash', payee: 'Bread'),
        automatic: true,
        activeFrom: d('2026-12-24'),
      ),
      deleted: false,
    );
    await tester.pumpAndSettle();
    expect(await tester.ledger.transactions.find('r_2026-12-24'), isNotNull);
  });

  testWidgets('automatic entries appear after midnight while open', (
    tester,
  ) async {
    final app = TestApp(now: DateTime(2026, 12, 24, 23, 59));
    await app.prepareEmpty();
    await tester.start(app);
    ok(
      await tester.ledger.planning.saveRule(
        RecurringRule(
          id: 'r',
          schedule: Schedule(
            frequency: Frequency.daily,
            start: d('2026-12-25'),
          ),
          template: expense('', -100, accountId: 'cash', payee: 'Bread'),
          automatic: true,
          activeFrom: d('2026-12-25'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsNothing);
    app.now = DateTime(2026, 12, 25, 0, 0, 1);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsOneWidget);
  });
}
