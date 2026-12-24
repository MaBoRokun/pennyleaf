import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart'
    show BooleanExpressionOperators, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/sync/sync_server.dart';

import '../support/device.dart';
import '../support/fake_sync_server.dart';
import '../support/random_user.dart';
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
        await randomChange(w, random, step);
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
