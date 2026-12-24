import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/repositories/accounts_repository.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/failure.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/domain/recurrence.dart';

import '../support/property.dart';
import '../support/world.dart';

void main() {
  late World w;
  setUp(() async {
    w = World();
    await w.seed();
  });
  tearDown(() => w.close());

  test('rejects an empty name and trims others', () async {
    failed<InvalidName>(await w.accounts.save(account('x', name: '  ')));
    failed<InvalidName>(await w.accounts.save(account('x', name: 'n' * 81)));
    expect(
      ok(await w.accounts.save(account('x', name: ' Cash '))).name,
      'Cash',
    );
    failed<TotalTooLarge>(
      await w.accounts.save(account('x', opening: maxAmountMinor + 1)),
    );
  });

  test('currency is locked once the account has history', () async {
    ok(await w.accounts.save(account('a', currency: usd)));
    ok(await w.accounts.save(account('a', currency: uah)));
    ok(await w.transactions.save(expense('t', -100)));
    final failure = failed<CurrencyLocked>(
      await w.accounts.save(account('a', currency: usd)),
    );
    expect(failure.transactionCount, 1);
  });

  test('balance is opening plus own and received amounts', () async {
    ok(await w.accounts.save(account('a', opening: 1000)));
    ok(await w.transactions.save(expense('t1', -300)));
    ok(await w.transactions.save(transfer('t2', 'a', 'b', 200)));
    ok(await w.transactions.save(transfer('t3', 'a', 'u', 100, received: 3)));
    expect(await w.balance('a'), 400);
    expect(await w.balance('b'), 200);
    expect(await w.balance('u'), 3);
  });

  test('adjustment creates one visible transaction', () async {
    ok(await w.transactions.save(expense('t', -300)));
    ok(await w.accounts.adjustBalance('a', 500));
    ok(await w.accounts.adjustBalance('a', 500));
    expect(await w.balance('a'), 500);
    final adjustments = await w.transactions.list(
      const TransactionFilter(kind: TransactionKind.adjustment),
    );
    expect(adjustments.single.minor, 800);
    failed<TotalTooLarge>(
      await w.accounts.adjustBalance('a', maxAmountMinor + 1000),
    );
    failed<NotFound>(await w.accounts.adjustBalance('nope', 1));
  });

  test('reorder and archive', () async {
    ok(await w.accounts.reorder(['u', 'a', 'b']));
    ok(await w.accounts.setArchived('a', archived: true));
    final all = await w.accounts.all();
    expect(all.map((a) => a.account.id), ['u', 'a', 'b']);
    expect(all[1].account.archived, isTrue);
  });

  test('deleting with transactions keeps every other balance', () async {
    ok(await w.transactions.save(expense('t1', -300)));
    ok(await w.transactions.save(transfer('t2', 'a', 'b', 200)));
    ok(await w.transactions.save(transfer('t3', 'b', 'a', 50)));
    ok(await w.accounts.delete('a', const DeleteTransactions()));
    expect((await w.accounts.all()).map((a) => a.account.id), ['b', 'u']);
    expect(await w.balance('b'), 150);
    final left = await w.transactions.list(const TransactionFilter());
    expect(left.map((t) => t.kind).toSet(), {TransactionKind.adjustment});
  });

  test('moving transactions moves the whole balance', () async {
    ok(await w.accounts.save(account('a', opening: 1000)));
    ok(await w.transactions.save(expense('t1', -300)));
    ok(await w.transactions.save(transfer('t2', 'a', 'b', 200)));
    ok(await w.transactions.save(transfer('t3', 'u', 'a', 2, received: 80)));
    ok(await w.accounts.delete('a', const MoveTransactions('b')));
    expect(await w.balance('b'), 1000 - 300 + 80);
    expect(await w.balance('u'), -2);
    failed<DifferentCurrencies>(
      await w.accounts.delete('b', const MoveTransactions('u')),
    );
    expect(await w.accounts.transactionCount('b'), 2);
  });

  test('joining accounts keeps the difference inside a transfer', () async {
    // Sync can bring this: one device changes the currency of an empty account
    // while another adds a transfer to it.
    await w.db.transaction(
      () => w.store.put(transfer('t', 'a', 'b', 500, received: 480)),
    );
    final before = await w.balance('a') + await w.balance('b');
    ok(await w.accounts.delete('a', const MoveTransactions('b')));
    expect(await w.balance('b'), before);
    final rest = (await w.transactions.list(const TransactionFilter())).single;
    expect((rest.kind, rest.minor), (TransactionKind.adjustment, -20));
  });

  test('recurring entries move or go with their account', () async {
    RecurringRule rule(String id, Transaction template) => RecurringRule(
      id: id,
      schedule: Schedule(frequency: Frequency.monthly, start: d('2026-04-01')),
      template: template,
      automatic: true,
      activeFrom: d('2026-04-01'),
    );
    ok(await w.planning.saveRule(rule('rent', expense('', -5))));
    ok(
      await w.planning.saveRule(
        rule('save', transfer('', 'a', 'u', 40, received: 1)),
      ),
    );
    ok(await w.planning.saveRule(rule('inner', transfer('', 'a', 'b', 40))));
    ok(await w.accounts.delete('a', const MoveTransactions('b')));
    final rules = {for (final r in await w.planning.rules()) r.id: r.template};
    expect(rules.keys, unorderedEquals(['rent', 'save']));
    expect(rules['rent']!.accountId, 'b');
    expect((rules['save']!.accountId, rules['save']!.toAccountId), ('b', 'u'));
    ok(await w.accounts.delete('b', const DeleteTransactions()));
    expect(await w.planning.rules(), isEmpty);
  });

  test('daily changes add up to the balance', () async {
    ok(await w.transactions.save(expense('t1', -300)));
    ok(await w.transactions.save(expense('t2', -200)));
    ok(await w.transactions.save(transfer('t3', 'b', 'a', 50)));
    ok(await w.transactions.save(expense('t4', -7, date: '2026-01-01')));
    final changes = await w.accounts.changes('a');
    expect(changes.map((c) => ('${c.date}', c.minor)), [
      ('2026-01-01', -7),
      ('2026-03-10', -450),
    ]);
  });

  test('a stream emits again after a transaction changes', () async {
    final balances = w.accounts.watchAll().map(
      (all) => all.first.balance.minor,
    );
    final seen = expectLater(balances, emitsThrough(-100));
    ok(await w.transactions.save(expense('t', -100)));
    await seen;
  });

  group('property', () {
    for (var seed = 1; seed <= 20; seed++) {
      test('balances equal the sum of history, seed $seed', () async {
        final r = seededRandom(seed);
        final expected = {'a': 0, 'b': 0, 'u': 0};
        final live = <String, Transaction>{};
        void apply(Transaction t, int sign) {
          expected[t.accountId] = expected[t.accountId]! + sign * t.minor;
          if (t.toAccountId case final to?) {
            expected[to] = expected[to]! + sign * t.toMinor!;
          }
        }

        for (var step = 0; step < 60; step++) {
          final id = 't${r.nextInt(25)}';
          if (r.nextInt(4) == 0 && live.containsKey(id)) {
            ok(await w.transactions.delete(id));
            apply(live.remove(id)!, -1);
            continue;
          }
          final amount = randomBetween(r, 1, 1000000);
          final t = switch (r.nextInt(4)) {
            0 => transfer(id, 'a', 'b', amount),
            1 => transfer(id, 'b', 'u', amount, received: 1 + r.nextInt(99)),
            2 => expense(
              id,
              amount,
              kind: TransactionKind.income,
              category: 'salary',
            ),
            _ => expense(id, -amount),
          };
          ok(await w.transactions.save(t));
          if (live[id] case final old?) apply(old, -1);
          live[id] = t;
          apply(t, 1);
        }
        for (final id in expected.keys) {
          expect(await w.balance(id), expected[id], reason: id);
        }
      });
    }
  });
}
