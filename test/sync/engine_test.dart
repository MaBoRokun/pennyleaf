import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/repositories/accounts_repository.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/data/sync/sync_server.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/recurrence.dart';

import '../support/device.dart';
import '../support/fake_sync_server.dart';
import '../support/world.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late FakeSyncServer server;
  late Device a;
  late Device b;

  setUp(() async {
    server = FakeSyncServer();
    a = Device('a', server);
    b = Device('b', server);
    await a.w.seed();
    await a.sync();
    await b.sync();
  });
  tearDown(() async {
    await a.w.close();
    await b.w.close();
  });

  Future<Transaction?> onB(String id) => b.w.transactions.find(id);

  test('a second device receives everything', () async {
    ok(await a.w.transactions.save(expense('t', -100, tags: ['x'])));
    await a.sync();
    await b.sync();
    expect((await onB('t'))!.tags, ['x']);
    expect(await b.contents(), await a.contents());
    expect((await a.w.sync.counts()).waiting, 0);
    expect((await a.w.sync.counts()).lastSuccess, isNotNull);
  });

  test('a rolled back change leaves no outbox entry', () async {
    failed(await a.w.transactions.save(expense('t', -100, category: 'nope')));
    expect((await a.w.sync.counts()).waiting, 0);
  });

  test('many edits before a sync become one operation', () async {
    for (var i = 1; i <= 5; i++) {
      ok(await a.w.transactions.save(expense('t', -i)));
    }
    expect((await a.w.sync.counts()).waiting, 1);
    final before = server.revision;
    await a.sync();
    expect(server.revision, before + 1);
  });

  test('the later edit wins and the other one can be restored', () async {
    ok(await a.w.transactions.save(expense('t', -100, payee: 'first')));
    await a.sync();
    await b.sync();
    ok(await a.w.transactions.save(expense('t', -200, payee: 'from a')));
    ok(await b.w.transactions.save(expense('t', -300, payee: 'from b')));
    await a.sync();
    await b.sync();
    await a.sync();
    expect((await a.w.transactions.find('t'))!.payee, 'from b');
    final conflict = (await b.w.sync.conflicts()).single;
    expect((conflict.value as Transaction).payee, 'from a');
    expect(conflict.byDeletion, isFalse);
    expect(await a.w.sync.conflicts(), isEmpty);

    ok(await b.w.sync.restore(conflict));
    await b.sync();
    await a.sync();
    expect((await a.w.transactions.find('t'))!.payee, 'from a');
    expect(await b.w.sync.conflicts(), isEmpty);
  });

  test('a deletion wins over an edit, which goes to the log', () async {
    ok(await a.w.transactions.save(expense('t', -100)));
    await a.sync();
    await b.sync();
    ok(await a.w.transactions.delete('t'));
    ok(await b.w.transactions.save(expense('t', -100, note: 'edited')));
    await a.sync();
    await b.sync();
    expect(await onB('t'), isNull);
    final conflict = (await b.w.sync.conflicts()).single;
    expect((conflict.value as Transaction).note, 'edited');
    expect(conflict.byDeletion, isTrue);

    // Restoring knows about the deletion, so it is allowed.
    ok(await b.w.sync.restore(conflict));
    await b.sync();
    await a.sync();
    expect((await a.w.transactions.find('t'))!.note, 'edited');
  });

  test('undo of a deletion that was synced already works', () async {
    ok(await a.w.transactions.save(expense('t', -100)));
    await a.sync();
    ok(await a.w.transactions.delete('t'));
    await a.sync();
    ok(await a.w.transactions.restore('t'));
    await a.sync();
    await b.sync();
    expect(await onB('t'), isNotNull);
  });

  test('two devices create the same recurring entry once', () async {
    ok(
      await a.w.planning.saveRule(
        RecurringRule(
          id: 'r',
          schedule: Schedule(
            frequency: Frequency.monthly,
            start: d('2026-01-31'),
          ),
          template: expense('', -100, payee: 'Rent'),
          automatic: true,
          activeFrom: d('2026-01-31'),
        ),
      ),
    );
    await a.sync();
    await b.sync();
    expect(ok(await a.w.planning.createDue()), 2);
    expect(ok(await b.w.planning.createDue()), 2);
    final january = (await a.w.transactions.find('r_2026-01-31'))!;
    ok(
      await a.w.transactions.save(
        expense('r_2026-01-31', -777, date: '${january.date}'),
      ),
    );
    ok(await a.w.transactions.delete('r_2026-02-28'));
    await a.sync();
    await b.sync();
    await a.sync();
    // The generated copies of b replace neither the edit nor the deletion.
    expect((await onB('r_2026-01-31'))!.minor, -777);
    expect(await onB('r_2026-02-28'), isNull);
    expect(await b.w.sync.conflicts(), isEmpty);
    expect(await a.contents(), await b.contents());
  });

  test('default categories do not replace renamed ones', () async {
    final food =
        (await a.w.store.get(RecordType.category, 'food'))!.value as Category;
    ok(
      await a.w.categories.save(
        Category(id: 'food', name: 'Meals', kind: food.kind, icon: food.icon),
      ),
    );
    await a.sync();
    final c = Device('c', server);
    ok(await c.w.settings.setUp(usd, 'uk'));
    await c.sync();
    final synced =
        (await c.w.store.get(RecordType.category, 'food'))!.value as Category;
    expect(synced.name, 'Meals');
    expect((await c.w.settings.ledger())!.base, uah);
    expect(await c.contents(), await a.contents());
    await c.w.close();
  });

  test('children wait for their parents', () async {
    ok(await a.w.accounts.save(account('new')));
    ok(await a.w.transactions.save(expense('t', -100, accountId: 'new')));
    await a.sync();
    // The account changes again, so it now comes after its transaction.
    ok(await a.w.accounts.save(account('new', name: 'Renamed')));
    await a.sync();
    b.server.pageSize = 1;
    await b.sync();
    expect(await onB('t'), isNotNull);
    expect(await b.w.balance('new'), -100);
    expect(await b.w.db.select(b.w.db.syncDeferred).get(), isEmpty);
  });

  test('an entry for an account deleted elsewhere is kept', () async {
    ok(await a.w.accounts.delete('b', const DeleteTransactions()));
    ok(await b.w.transactions.save(expense('t', -100, accountId: 'b')));
    await a.sync();
    await b.sync();
    await a.sync();
    expect(await a.w.transactions.find('t'), isNotNull);
    expect(await a.contents(), await b.contents());
  });

  test('a lost answer does not repeat the operation', () async {
    ok(await a.w.transactions.save(expense('t', -100)));
    a.server.loseNextAnswer = true;
    await expectLater(a.sync(), throwsA(isA<SyncException>()));
    expect((await a.w.sync.counts()).waiting, 1);
    final revision = server.revision;
    // An edit made before the retry must not be hidden by the old answer.
    ok(await a.w.transactions.save(expense('t', -200)));
    await a.sync();
    expect(server.revision, revision + 1);
    expect(server.lost, isEmpty);
    await b.sync();
    expect((await onB('t'))!.minor, -200);
  });

  test('a newer data format stops sync and keeps data usable', () async {
    server.schemaVersion = 2;
    ok(await a.w.transactions.save(expense('t', -100)));
    await expectLater(
      a.sync(),
      throwsA(
        isA<SyncException>().having(
          (e) => e.problem,
          'problem',
          SyncProblem.updateApp,
        ),
      ),
    );
    expect(await a.w.transactions.find('t'), isNotNull);
    ok(await a.w.transactions.save(expense('u', -100)));
  });

  test('a refused entry is reported, kept, and sent once corrected', () async {
    a.server.refuse = 'zero_amount';
    ok(await a.w.transactions.save(expense('t', -100)));
    ok(await a.w.transactions.save(expense('u', -100)));
    await a.sync();
    var counts = await a.w.sync.counts();
    expect((counts.waiting, counts.refused), (2, 2));
    a.server.refuse = null;
    ok(await a.w.transactions.save(expense('t', -200)));
    expect((await a.w.sync.counts()).refused, 1);
    await a.sync();
    counts = await a.w.sync.counts();
    expect((counts.waiting, counts.refused), (0, 0));
  });

  test('an edit during a refused request is sent, not the old one', () async {
    ok(await a.w.transactions.save(expense('t', -100)));
    a.server
      ..refuse = 'zero_amount'
      ..duringPush = () async =>
          ok(await a.w.transactions.save(expense('t', -200)));
    await a.sync();
    expect((await a.w.sync.counts()).waiting, 1);
    a.server
      ..refuse = null
      ..duringPush = null;
    await a.sync();
    await b.sync();
    expect((await onB('t'))!.minor, -200);
    expect((await a.w.sync.counts()).waiting, 0);
  });

  test(
    'a late copy of a refused entry does not swallow the correction',
    () async {
      a.server.refuse = 'missing_reference';
      ok(await a.w.transactions.save(expense('t', -100)));
      await a.sync();
      final refused = a.server.lastPush!;
      a.server.refuse = null;
      await server.push(1, refused);
      ok(await a.w.transactions.save(expense('t', -200)));
      await a.sync();
      await b.sync();
      expect((await onB('t'))!.minor, -200);
    },
  );

  test('stopping ends a run and loses nothing', () async {
    ok(await a.w.transactions.save(expense('t', -100)));
    final running = a.sync();
    final stopped = a.engine.stop();
    await expectLater(running, throwsA(isA<SyncException>()));
    await stopped;
    a.restart();
    await a.sync();
    await b.sync();
    expect(await onB('t'), isNotNull);
    expect((await a.w.sync.counts()).waiting, 0);
  });

  test('a clock that is wrong by a year changes nothing', () async {
    a.w.now = DateTime(2025);
    b.w.now = DateTime(2027);
    ok(await a.w.transactions.save(expense('t', -100, payee: 'a')));
    await a.sync();
    await b.sync();
    ok(await b.w.transactions.save(expense('t', -100, payee: 'b')));
    await b.sync();
    ok(await a.w.transactions.save(expense('t', -100, payee: 'a again')));
    await a.sync();
    await b.sync();
    expect((await onB('t'))!.payee, 'a again');
  });

  test('restoring a backup reaches the other device', () async {
    ok(await a.w.transactions.save(expense('kept', -100)));
    final backup = ok(await a.w.files.createBackup('password'));
    ok(await a.w.transactions.save(expense('extra', -100)));
    await a.sync();
    await b.sync();
    ok(await a.w.files.restoreBackup(backup, 'password'));
    await a.sync();
    await b.sync();
    expect(await onB('kept'), isNotNull);
    expect(await onB('extra'), isNull);
    expect(await a.contents(), await b.contents());
  });

  test('local data can be copied into the account', () async {
    final local = World();
    await local.seed();
    ok(await local.accounts.save(account('mine', opening: 500)));
    ok(await local.transactions.save(expense('m', -100, accountId: 'mine')));
    ok(await local.transactions.save(expense('gone', -100)));
    ok(await local.transactions.delete('gone'));
    expect(ok(await a.w.sync.copyFrom(local.store)), greaterThan(0));
    await a.sync();
    await b.sync();
    expect(await b.w.balance('mine'), 400);
    expect(
      await local.transactions.list(const TransactionFilter()),
      hasLength(1),
    );
    await local.close();
  });

  test('a month offline is sent in several batches', () async {
    await a.w.db.transaction(() async {
      for (var i = 0; i < 450; i++) {
        await a.w.store.put(expense('t$i', -1));
      }
    });
    await a.sync();
    await b.sync();
    expect((await a.w.sync.counts()).waiting, 0);
    expect(await b.w.balance('a'), -450);
  });

  test('dismissing removes a conflict', () async {
    ok(await a.w.transactions.save(expense('t', -100, payee: 'a')));
    ok(await b.w.transactions.save(expense('t', -100, payee: 'b')));
    await a.sync();
    await b.sync();
    final conflict = (await b.w.sync.watchConflicts().first).single;
    ok(await b.w.sync.dismiss(conflict));
    expect(await b.w.sync.conflicts(), isEmpty);
  });
}
