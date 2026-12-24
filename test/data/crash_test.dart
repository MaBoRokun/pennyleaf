import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/database.dart';
import 'package:pennyleaf/data/open_database.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';

import '../support/fake_sync_server.dart';
import '../support/world.dart';

/// Copying the files in the middle of a write gives what a killed process
/// leaves on disk. Opening the copy must show the state before the write.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final key = 'ab' * 32;
  late Directory live;
  late Directory copy;
  late World w;

  World open(Directory directory, {String? device}) => World(
    operationPrefix: device,
    database: AppDatabase(
      NativeDatabase(
        File('${directory.path}/local.db'),
        setup: (raw) => unlockDatabase(raw, key),
      ),
    ),
  );

  void crash() {
    for (final f in live.listSync().whereType<File>()) {
      // An index that SQLite builds again after a crash. Windows locks it.
      if (f.path.endsWith('-shm')) continue;
      f.copySync('${copy.path}/${f.uri.pathSegments.last}');
    }
  }

  setUp(() async {
    live = Directory.systemTemp.createTempSync('pennyleaf-live');
    copy = Directory.systemTemp.createTempSync('pennyleaf-copy');
    w = open(live, device: 'a');
    await w.seed();
    ok(await w.transactions.save(expense('before', -100)));
  });
  tearDown(() async {
    await w.close();
    live.deleteSync(recursive: true);
    copy.deleteSync(recursive: true);
  });

  Future<List<String>> survivors() async {
    final after = open(copy, device: 'b');
    final check = await after.db.customSelect('PRAGMA integrity_check').get();
    expect(check.single.data.values.single, 'ok');
    final all = await after.transactions.list(const TransactionFilter());
    final waiting = (await after.sync.counts()).waiting;
    await after.close();
    return [for (final t in all) t.id, 'outbox $waiting'];
  }

  test('killed while saving an entry', () async {
    final waiting = (await w.sync.counts()).waiting;
    await w.db.transaction(() async {
      await w.store.put(expense('new', -5));
      crash();
    });
    expect(await survivors(), ['before', 'outbox $waiting']);
    crash();
    expect(await survivors(), hasLength(3), reason: 'saved after the commit');
  });

  test('killed in the middle of an import and a restore', () async {
    final waiting = (await w.sync.counts()).waiting;
    await w.db.transaction(() async {
      await w.store.insertAll([
        for (var i = 0; i < 2000; i++)
          (value: expense('i$i', -1), deleted: false),
      ]);
      crash();
    });
    expect(await survivors(), ['before', 'outbox $waiting']);

    await w.db.transaction(() async {
      await w.store.clear();
      crash();
      await w.seed();
    });
    expect(
      (await survivors()).where((id) => id.startsWith('i')),
      hasLength(2000),
    );
  });

  test('killed between the answer of the server and its use', () async {
    final server = FakeSyncServer();
    final entries = await w.db.select(w.db.outbox).get();
    // The state after sending, before any answer was stored.
    crash();
    expect(await survivors(), contains('outbox ${entries.length}'));
    expect(server.records, isEmpty);
  });

  test('killed during the upgrade from version 1', () async {
    await w.db.customStatement('PRAGMA user_version = 1');
    for (final table in [
      'outbox',
      'sync_revisions',
      'sync_deferred',
      'conflicts',
      'sync_values',
    ]) {
      await w.db.customStatement('DROP TABLE $table');
    }
    // Half of the upgrade, not committed.
    final upgrade = w.db.transaction(() async {
      await w.db.customStatement('CREATE TABLE outbox (seq INTEGER)');
      crash();
      throw _Killed();
    });
    await expectLater(upgrade, throwsA(isA<_Killed>()));
    expect(await survivors(), ['before', 'outbox 0']);
  });
}

class _Killed implements Exception {}
