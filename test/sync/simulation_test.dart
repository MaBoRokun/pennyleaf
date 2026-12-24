import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart'
    show BooleanExpressionOperators, driftRuntimeOptions;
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

/// Three devices do random things over a bad connection. In the end they must
/// agree with each other and with the server, and every version that lost must
/// be in a conflict log.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const seeds = 30;
  const steps = 160;

  var conflicts = 0;
  tearDownAll(() {
    // Without conflicts the runs above would prove little.
    expect(conflicts, greaterThan(seeds));
  });

  for (var seed = 1; seed <= seeds; seed++) {
    test('devices agree after $steps random steps, seed $seed', () async {
      final random = Random(seed);
      final server = FakeSyncServer();
      final networks = [
        for (var i = 0; i < 3; i++) UnreliableServer(server, random),
      ];
      final devices = [for (final (i, n) in networks.indexed) Device('d$i', n)];
      for (final device in devices) {
        ok(await device.w.settings.setUp(uah, 'en'));
      }
      ok(await devices.first.w.accounts.save(account('a')));
      ok(await devices.first.w.accounts.save(account('b')));

      // The last version of each record that the user of each device wrote.
      final written = [for (final _ in devices) <String, String>{}];
      Future<void> change(int i, int step) async {
        final w = devices[i].w;
        await _change(w, random, step);
        final unsent = await (w.db.select(
          w.db.outbox,
        )..where((o) => o.sentPayload.isNull() & o.generated.not())).get();
        for (final row in unsent) {
          final type = RecordType.values.byName(row.type);
          final record = (await w.store.get(type, row.recordId))!;
          written[i]['${row.type}/${row.recordId}'] = FakeSyncServer.version(
            row.type,
            row.recordId,
            record.deleted,
            recordToJson(record.value),
          );
        }
      }

      for (final (i, n) in networks.indexed) {
        n.meanwhile = () async {
          if (random.nextInt(4) == 0) await change(i, -1);
        };
      }

      Future<void> trySync(Device device) async {
        try {
          await device.sync();
        } on SyncException {
          // The connection failed. The next attempt continues.
        }
      }

      for (var step = 0; step < steps; step++) {
        final i = random.nextInt(3);
        final device = devices[i];
        if (random.nextInt(3) == 0) {
          await trySync(device);
        } else {
          await change(i, step);
        }
        if (random.nextInt(25) == 0) device.restart();
      }

      for (final n in networks) {
        n.broken = false;
      }
      // Two rounds: the first sends everything, the second fetches it.
      for (var round = 0; round < 2; round++) {
        for (final device in devices) {
          await device.sync();
        }
      }

      final expected = {
        for (final MapEntry(:key, :value) in server.records.entries)
          '${key.$1}/${key.$2}': '${value.deleted} ${value.data}',
      };
      for (final device in devices) {
        expect(await device.contents(), expected);
        final counts = await device.w.sync.counts();
        expect((counts.waiting, counts.refused), (0, 0));
        expect(
          await device.w.db.select(device.w.db.syncDeferred).get(),
          isEmpty,
        );
      }

      conflicts += server.lost.length;
      final logged = <String>{};
      final loggedIds = <String>{};
      for (final device in devices) {
        for (final c in await device.w.sync.conflicts()) {
          final id = '${c.type.name}/${recordId(c.value)}';
          logged.add('$id ${jsonEncode(recordToJson(c.value))}');
          loggedIds.add(id);
        }
      }
      for (final (type, id, data) in server.lost) {
        if (data.isEmpty) {
          expect(loggedIds, contains('$type/$id'));
        } else {
          expect(logged, contains('$type/$id $data'));
        }
      }
      for (final versions in written) {
        for (final MapEntry(key: id, value: version) in versions.entries) {
          // A deletion took effect if anybody's deletion was stored.
          final survived = version.startsWith('$id true ')
              ? server.history.any((v) => v.startsWith('$id true '))
              : server.history.contains(version) ||
                    logged.contains(version.replaceFirst(' false ', ' '));
          expect(survived, isTrue, reason: 'Lost without a trace: $version');
        }
      }
      for (final device in devices) {
        await device.w.close();
      }
    });
  }
}

/// One random action of a user. Some are refused, as they would be in the app.
Future<void> _change(World w, Random random, int step) async {
  final accounts = [for (final a in await w.accounts.all()) a.account.id];
  final entries = await w.transactions.list(const TransactionFilter());
  String anyAccount() => accounts[random.nextInt(accounts.length)];
  final amount = 1 + random.nextInt(5000);
  switch (random.nextInt(12)) {
    case 0 || 1 || 2 when accounts.isNotEmpty:
      await w.transactions.save(
        expense(
          't${random.nextInt(40)}',
          -amount,
          accountId: anyAccount(),
          category: ['food', 'cafes', 'home', 'c1'][random.nextInt(4)],
          payee: 'step $step',
        ),
      );
    case 3 when accounts.length > 1:
      final from = anyAccount();
      final to = anyAccount();
      await w.transactions.save(
        transfer('m${random.nextInt(9)}', from, to, amount),
      );
    case 4 || 5 when entries.isNotEmpty:
      await w.transactions.delete(entries[random.nextInt(entries.length)].id);
    case 6:
      await w.transactions.restore('t${random.nextInt(40)}');
    case 7:
      await w.accounts.save(
        account(['a', 'b', 'x', 'y'][random.nextInt(4)], name: 'step $step'),
      );
    case 8 when accounts.length > 1 && random.nextInt(4) == 0:
      final from = anyAccount();
      final to = anyAccount();
      await w.accounts.delete(
        from,
        random.nextBool() || from == to
            ? const DeleteTransactions()
            : MoveTransactions(to),
      );
    case 9:
      await w.categories.save(
        Category(
          id: 'c1',
          name: 'step $step',
          kind: CategoryKind.expense,
          parentId: random.nextBool() ? 'home' : null,
        ),
      );
    case 10 when accounts.isNotEmpty:
      await w.planning.saveRule(
        RecurringRule(
          id: 'r${random.nextInt(2)}',
          schedule: Schedule(
            frequency: Frequency.monthly,
            start: d('2025-12-31'),
          ),
          template: expense('', -amount, accountId: anyAccount()),
          automatic: true,
          activeFrom: d('2025-12-31'),
        ),
      );
    case 11:
      await w.planning.createDue();
  }
}
