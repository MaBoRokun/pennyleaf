import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/budget.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/failure.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/domain/recurrence.dart';

import '../support/world.dart';

RecurringRule rule({
  String start = '2025-12-31',
  bool automatic = true,
  int minor = -100,
  Frequency frequency = Frequency.monthly,
}) => RecurringRule(
  id: 'r',
  schedule: Schedule(frequency: frequency, start: d(start)),
  template: expense('', minor),
  automatic: automatic,
  activeFrom: d(start),
);

void main() {
  late World w;
  setUp(() async {
    w = World(); // 2026-03-15
    await w.seed();
  });
  tearDown(() => w.close());

  Future<List<String>> dates() async => [
    for (final t in await w.transactions.list(const TransactionFilter()))
      '${t.date}',
  ];

  group('recurring', () {
    test(
      'creates missed occurrences once, even from racing launches',
      () async {
        ok(await w.planning.saveRule(rule()));
        final results = await Future.wait([
          w.planning.createDue(),
          w.planning.createDue(),
        ]);
        expect(results.map(ok), [3, 0]);
        expect(await dates(), ['2026-02-28', '2026-01-31', '2025-12-31']);
        expect(ok(await w.planning.createDue()), 0);
      },
    );

    test('a deleted occurrence is not created again', () async {
      ok(await w.planning.saveRule(rule()));
      ok(await w.planning.createDue());
      ok(await w.transactions.delete('r_2026-01-31'));
      expect(ok(await w.planning.createDue()), 0);
      expect(await dates(), ['2026-02-28', '2025-12-31']);
    });

    test('a clock set backwards creates nothing and loses nothing', () async {
      ok(await w.planning.saveRule(rule()));
      ok(await w.planning.createDue());
      w.now = DateTime(2020);
      expect(ok(await w.planning.createDue()), 0);
      w.now = DateTime(2026, 3, 31);
      expect(ok(await w.planning.createDue()), 1);
      expect(await dates(), hasLength(4));
    });

    test('confirmation rules wait, can be confirmed or skipped', () async {
      ok(await w.planning.saveRule(rule(automatic: false)));
      expect(ok(await w.planning.createDue()), 0);
      var state = await w.planning.occurrences();
      expect(state.waiting.map((o) => '${o.date}'), [
        '2025-12-31',
        '2026-01-31',
        '2026-02-28',
      ]);
      expect(state.upcoming.map((o) => '${o.date}'), ['2026-03-31']);
      ok(await w.planning.confirm(state.waiting[0]));
      ok(await w.planning.skip(state.waiting[1]));
      state = await w.planning.occurrences();
      expect(state.waiting.map((o) => '${o.date}'), ['2026-02-28']);
      expect(await dates(), ['2025-12-31']);
    });

    test(
      'editing a rule keeps past entries and adds none to the past',
      () async {
        ok(await w.planning.saveRule(rule()));
        ok(await w.planning.createDue());
        ok(await w.planning.saveRule(rule(start: '2025-12-10', minor: -900)));
        expect(ok(await w.planning.createDue()), 0);
        final all = await w.transactions.list(const TransactionFilter());
        expect(all.map((t) => t.minor).toSet(), {-100});
        w.now = DateTime(2026, 4, 10);
        expect(ok(await w.planning.createDue()), 1);
        expect((await w.transactions.find('r_2026-04-10'))!.minor, -900);
      },
    );

    test('editing keeps occurrences that still wait', () async {
      ok(await w.planning.saveRule(rule(automatic: false)));
      final first = (await w.planning.occurrences()).waiting.first;
      ok(await w.planning.confirm(first));
      final saved = ok(
        await w.planning.saveRule(rule(automatic: false, minor: -5)),
      );
      expect('${saved.activeFrom}', '2026-01-31');
      expect((await w.planning.occurrences()).waiting, hasLength(2));
    });

    test('deleting a rule keeps the past and asks about the future', () async {
      ok(await w.planning.saveRule(rule()));
      ok(await w.planning.createDue());
      final next = (await w.planning.occurrences()).upcoming.first;
      ok(await w.planning.confirm(next));
      expect(await w.planning.futureEntryCount('r'), 1);
      ok(await w.planning.deleteRule('r', deleteFuture: true));
      expect(await dates(), hasLength(3));
      expect(await w.planning.rules(), isEmpty);
      expect(ok(await w.planning.createDue()), 0);
      failed<NotFound>(await w.planning.deleteRule('x', deleteFuture: false));
    });

    test('a rule for an account deleted elsewhere rests', () async {
      ok(await w.planning.saveRule(rule()));
      // As sync writes it: the account is gone, the rule is not.
      await w.store.write(account('a'), deleted: true);
      expect(ok(await w.planning.createDue()), 0);
      expect((await w.planning.occurrences()).upcoming, isEmpty);
      expect(await w.planning.rules(), hasLength(1));
    });

    test('an invalid rule is refused', () async {
      failed<InvalidTransaction>(await w.planning.saveRule(rule(minor: 0)));
    });
  });

  group('budgets', () {
    final march = budgetPeriod(d('2026-03-15'), 1);
    Future<Result<void>> save(
      int minor, {
      String? id,
      String? category = 'food',
      bool rollover = false,
      DateRange? period,
    }) => w.planning.saveBudget(
      id: id,
      categoryId: category,
      currency: uah,
      rollover: rollover,
      period: period ?? march,
      minor: minor,
    );

    test('counts subcategories, refunds and splits', () async {
      ok(await save(1000));
      ok(await save(5000, category: null));
      ok(await w.transactions.save(expense('1', -300, category: 'cafes')));
      ok(await w.transactions.save(expense('2', 50)));
      ok(
        await w.transactions.save(
          expense(
            '3',
            -500,
            splits: [
              (categoryId: 'food', minor: -100),
              (categoryId: 'home', minor: -400),
            ],
          ),
        ),
      );
      ok(await w.transactions.save(transfer('4', 'a', 'b', 999)));
      final views = await w.planning.budgetViews(march);
      expect(views.map((v) => v.status!.spent), [750, 350]);
      expect(views.first.budget.categoryId, isNull);
    });

    test('rolls over from earlier periods only when asked', () async {
      final january = shiftPeriod(march, -2);
      ok(await save(1000, rollover: true, period: january));
      ok(await w.transactions.save(expense('1', -1500, date: '2026-01-20')));
      final status = (await w.planning.budgetViews(march)).single.status!;
      expect(status.carried, 500);
      final id = (await w.planning.budgetViews(march)).single.budget.id;
      ok(await save(2000, id: id));
      final changed = (await w.planning.budgetViews(march)).single;
      expect((changed.status!.limit, changed.status!.carried), (2000, 0));
      expect(changed.budget.limits, hasLength(2));
    });

    test('lists spending without a rate instead of guessing', () async {
      ok(await save(100000));
      ok(await w.transactions.save(expense('1', -200, accountId: 'u')));
      var view = (await w.planning.budgetViews(march)).single;
      expect(view.status!.spent, 0);
      expect(view.unconverted, {usd: 200});
      final rate = ExchangeRate(
        from: usd,
        to: uah,
        date: d('2026-03-01'),
        rate: Rate(40, 0),
      );
      ok(await w.planning.saveRate(rate));
      view = (await w.planning.budgetViews(march)).single;
      expect(view.status!.spent, 8000);
      expect(view.unconverted, isEmpty);
      ok(await w.planning.deleteRate(rate));
      expect(await w.planning.rates(), isEmpty);
    });

    test('allows one budget per category', () async {
      ok(await save(1000));
      failed<BudgetExists>(await save(1000));
      failed<TotalTooLarge>(await save(-1, category: 'home'));
      final id = (await w.planning.budgetViews(march)).single.budget.id;
      ok(await w.planning.deleteBudget(id));
      expect(await w.planning.budgetViews(march), isEmpty);
    });
  });

  group('categories', () {
    Category category(String id, {String? parent, String name = 'New'}) =>
        Category(
          id: id,
          name: name,
          kind: CategoryKind.expense,
          parentId: parent,
        );

    test('allow two levels of one kind', () async {
      ok(await w.categories.save(category('x', parent: 'food')));
      failed<InvalidCategoryLevel>(
        await w.categories.save(category('y', parent: 'cafes')),
      );
      failed<InvalidCategoryLevel>(
        await w.categories.save(category('y', parent: 'salary')),
      );
      failed<InvalidCategoryLevel>(
        await w.categories.save(category('food', parent: 'home')),
      );
      failed<InvalidName>(await w.categories.save(category('y', name: ' ')));
    });

    test('in use can only be merged', () async {
      ok(await w.transactions.save(expense('1', -100, category: 'gifts')));
      final failure = failed<CategoryInUse>(await w.categories.delete('gifts'));
      expect(failure.transactionCount, 1);
      ok(await w.categories.delete('travel'));
      failed<InvalidCategoryLevel>(await w.categories.delete('food'));
    });

    test('merge moves transactions, rules, children and budgets', () async {
      final march = budgetPeriod(d('2026-03-15'), 1);
      for (final (category, minor) in [('food', 1000), ('home', 500)]) {
        ok(
          await w.planning.saveBudget(
            id: null,
            categoryId: category,
            currency: uah,
            rollover: false,
            period: march,
            minor: minor,
          ),
        );
      }
      ok(await w.transactions.save(expense('1', -100)));
      ok(await w.planning.saveRule(rule()));
      ok(await w.categories.merge('food', 'home'));
      final view = (await w.planning.budgetViews(march)).single;
      expect((view.budget.categoryId, view.status!.limit), ('home', 1500));
      expect(view.status!.spent, 100);
      expect(
        (await w.planning.rules()).single.template.splits.single.categoryId,
        'home',
      );
      final all = await w.categories.watchAll().first;
      expect(all.firstWhere((c) => c.id == 'cafes').parentId, 'home');
      expect(all.firstWhere((c) => c.id == 'food').deleted, isTrue);
      failed<InvalidCategoryLevel>(await w.categories.merge('home', 'salary'));
    });

    test('a budget moves with its category, or goes with it', () async {
      final march = budgetPeriod(d('2026-03-15'), 1);
      ok(
        await w.planning.saveBudget(
          id: null,
          categoryId: 'food',
          currency: uah,
          rollover: true,
          period: march,
          minor: 1000,
        ),
      );
      ok(await w.categories.merge('food', 'travel'));
      final moved = (await w.planning.budgetViews(march)).single;
      expect(moved.budget.categoryId, 'travel');
      expect((moved.budget.rollover, moved.status!.limit), (true, 1000));
      for (final child in ['cafes', 'groceries']) {
        ok(await w.categories.delete(child));
      }
      ok(await w.categories.delete('travel'));
      expect(await w.planning.budgetViews(march), isEmpty);
    });

    test('merging a parent into its own child promotes the child', () async {
      ok(await w.categories.merge('food', 'cafes'));
      final all = await w.categories.watchAll().first;
      expect(all.firstWhere((c) => c.id == 'cafes').parentId, isNull);
      expect(all.firstWhere((c) => c.id == 'groceries').parentId, 'cafes');
    });
  });

  test('records survive a round trip through their wire form', () async {
    ok(await w.planning.saveRule(rule()));
    ok(await w.transactions.save(expense('1', -100, tags: ['t'])));
    for (final type in RecordType.values) {
      for (final record in await w.store.list(type)) {
        final json = recordToJson(record.value);
        final id = recordId(record.value);
        expect(RecordType.of(record.value), type);
        expect(recordToJson(recordFromJson(type, id, json)), json);
      }
      expect(() => recordFromJson(type, 'x', {}), throwsFormatException);
    }
  });
}
