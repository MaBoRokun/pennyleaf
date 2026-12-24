import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/database_opener.dart';
import 'package:pennyleaf/data/open_database.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';

final class MemoryKeyStore implements KeyStore {
  final values = <String, String>{};
  bool broken = false;

  @override
  Future<String?> read(String name) async =>
      broken ? throw Exception('unwrap failed') : values[name];
  @override
  Future<void> write(String name, String value) async => values[name] = value;
  @override
  Future<void> delete(String name) async => values.remove(name);
}

void main() {
  late Directory directory;
  late MemoryKeyStore keys;
  late DatabaseFiles files;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('pennyleaf');
    keys = MemoryKeyStore();
    files = DatabaseFiles(
      keys: keys,
      directory: () async => directory,
      random: Random(1),
    );
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<void> saveAccount() async {
    final db = await files.open('local');
    await RecordStore(db).put(
      Account(
        id: 'a',
        name: 'Secret wallet',
        type: AccountType.cash,
        currency: Currency.of('UAH'),
      ),
    );
    await db.close();
  }

  Matcher unavailable(DatabaseProblem problem) => throwsA(
    isA<DatabaseUnavailable>().having((e) => e.problem, 'problem', problem),
  );

  test('stores nothing readable on disk and opens again', () async {
    await saveAccount();
    for (final f in directory.listSync().whereType<File>()) {
      final bytes = String.fromCharCodes(f.readAsBytesSync());
      expect(bytes, isNot(contains('Secret wallet')));
      expect(bytes, isNot(contains('SQLite format 3')));
    }
    final db = await files.open('local');
    expect((await db.select(db.accounts).get()).single.name, 'Secret wallet');
    final cipher = await db.customSelect('PRAGMA cipher').getSingle();
    expect(cipher.data.values.single, 'chacha20', reason: 'docs/SECURITY.md');
    await db.close();
  });

  test('reports a lost or broken key and keeps the file', () async {
    await saveAccount();
    final before = (await files.file('local')).readAsBytesSync();
    final key = keys.values.remove('database_key')!;
    await expectLater(
      files.open('local'),
      unavailable(DatabaseProblem.keyLost),
    );
    keys.broken = true;
    await expectLater(
      files.open('local'),
      unavailable(DatabaseProblem.keyLost),
    );
    keys.broken = false;
    keys.values['database_key'] = key.replaceRange(0, 2, '00');
    await expectLater(
      files.open('local'),
      unavailable(DatabaseProblem.unreadable),
    );
    expect((await files.file('local')).readAsBytesSync(), before);
  });

  test('reports a corrupt file', () async {
    await saveAccount();
    (await files.file('local')).writeAsBytesSync(List.filled(4096, 7));
    await expectLater(
      files.open('local'),
      unavailable(DatabaseProblem.unreadable),
    );
  });

  test('a fresh start sets the old files aside', () async {
    await saveAccount();
    keys.values.clear();
    await files.setAside(DateTime(2026));
    final db = await files.open('local');
    expect(await db.select(db.accounts).get(), isEmpty);
    await db.close();
    expect(directory.listSync().whereType<Directory>(), hasLength(1));
  });

  test('a fresh start keeps the old key with the old files', () async {
    await saveAccount();
    final old = keys.values['database_key'];
    final now = DateTime(2026);
    await files.setAside(now);
    await (await files.open('local')).close();
    expect(keys.values['database_key'], isNot(old));
    expect(keys.values['database_key_${now.millisecondsSinceEpoch}'], old);

    // With both, the data can still be read.
    keys.values['database_key'] = old!;
    final aside = directory.listSync().whereType<Directory>().single;
    final rescued = DatabaseFiles(keys: keys, directory: () async => aside);
    final db = await rescued.open('local');
    expect((await db.select(db.accounts).get()).single.name, 'Secret wallet');
    await db.close();
  });

  test('a key left from an earlier install is replaced', () async {
    keys.values['database_key'] = 'ab' * 32;
    await (await files.open('local')).close();
    expect(keys.values['database_key'], isNot('ab' * 32));
    await files.delete('local');
    expect(directory.listSync().whereType<File>(), isEmpty);
  });
}
