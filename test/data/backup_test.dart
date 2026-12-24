import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/backup/backup_codec.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/sample_data.dart';
import 'package:pennyleaf/domain/failure.dart';

import '../support/world.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late World w;
  setUp(() async {
    w = World();
    await w.db.transaction(
      () => w.store.insertAll([
        for (final r in sampleRecords(w.today, 'uk'))
          (value: r, deleted: false),
      ]),
    );
  });
  tearDown(() => w.close());

  Future<Map<String, Object>> contents(World world) async => {
    for (final type in RecordType.values)
      for (final r in await world.store.list(type))
        '${type.name}/${recordId(r.value)}': (
          '${recordToJson(r.value)}',
          r.deleted,
        ),
  };

  test('restores exactly what was saved, deletions included', () async {
    ok(await w.transactions.delete('rent_2026-03-01'));
    final before = await contents(w);
    final file = ok(await w.files.createBackup('пароль'));
    expect(String.fromCharCodes(file), isNot(contains('Fresh')));

    final other = World();
    await other.seed();
    ok(await other.transactions.save(expense('mine', -1)));
    ok(await other.files.restoreBackup(file, 'пароль'));
    expect(await contents(other), before);
    expect(ok(await other.planning.createDue()), 0);
    await other.close();
  });

  test('anything wrong with the file leaves the data untouched', () async {
    final file = ok(await w.files.createBackup('right'));
    final before = await contents(w);
    Uint8List changed(int index, int value) =>
        Uint8List.fromList(file)..[index] = value;

    failed<BackupPasswordWrong>(await w.files.restoreBackup(file, 'wrong'));
    failed<BackupPasswordWrong>(
      await w.files.restoreBackup(changed(200, file[200] ^ 1), 'right'),
    );
    failed<BackupUnreadable>(
      await w.files.restoreBackup(file.sublist(0, file.length - 9), 'right'),
    );
    failed<BackupUnreadable>(
      await w.files.restoreBackup(file.sublist(0, 20), 'right'),
    );
    failed<BackupUnreadable>(
      await w.files.restoreBackup(changed(0, 0), 'right'),
    );
    failed<BackupPasswordWrong>(
      await w.files.restoreBackup(changed(10, file[10] ^ 1), 'right'),
    );
    failed<BackupUnreadable>(
      await w.files.restoreBackup(changed(38, 255), 'right'),
    );
    failed<BackupTooNew>(await w.files.restoreBackup(changed(9, 2), 'right'));
    expect(await contents(w), before);
  });

  test('an authentic file with broken references is refused', () async {
    final before = await contents(w);
    final file = await BackupCodec.encode({
      for (final type in RecordType.values) type: <StoredRecord>[],
      RecordType.transaction: [(value: expense('t', -1), deleted: false)],
    }, 'p');
    failed<BackupUnreadable>(await w.files.restoreBackup(file, 'p'));
    expect(await contents(w), before);
  });

  test('running out of storage leaves the data untouched', () async {
    final file = ok(await w.files.createBackup('p'));
    final target = World();
    await target.seed();
    final before = await contents(target);
    final pages = await target.db.customSelect('PRAGMA page_count').getSingle();
    await target.db.customStatement(
      'PRAGMA max_page_count = ${pages.read<int>('page_count') + 2}',
    );
    failed<StorageFull>(await target.files.restoreBackup(file, 'p'));
    expect(await contents(target), before);
    await target.close();
  });

  test('files of version 1 stay readable', () async {
    // Written by another program with other implementations of Argon2id and
    // AES-GCM. If this fails, people can no longer open their backups.
    final file = base64Decode(
      'UEVOTllMRUFGAQABAgMEBQYHCAkKCwwNDg9kZWZnaGlqa2xtbm8AAACGe7DoFQ+/p2aZ'
      'F/IhxTaasDsKzfxLkJfRHAwFf48sVgTj1TaVIcTW4mV6bLcEhq67ezBgWUAl0i/ayZe4'
      'jN8vKUevy8Z9wJddRsgbKcKU7SFDU64igPcQ9exK5t6TZB7F6KgF8XN96eKrznX72wzc'
      'onVal0VKzdm74AO1lebnYzMuBi0eePhVM4N+z2+xEHYImf6rR+J4',
    );
    final records = await BackupCodec.decode(file, 'пароль');
    expect((records[RecordType.setting]!.single.value as Setting).value, 'UAH');
    expect(records.keys, RecordType.values);
  });
}
