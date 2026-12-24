import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart';

import 'database.dart';
import 'database_opener.dart';

/// Small seam over secure storage, so tests can lose the key.
abstract interface class KeyStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
  Future<void> delete(String name);
}

final class SecureKeyStore implements KeyStore {
  const SecureKeyStore();

  static const _storage = FlutterSecureStorage(
    // Readable after the first unlock, so a scheduled launch can open the data.
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  @override
  Future<String?> read(String name) => _storage.read(key: name);

  @override
  Future<void> write(String name, String value) =>
      _storage.write(key: name, value: value);

  @override
  Future<void> delete(String name) => _storage.delete(key: name);
}

/// Opens the encrypted database files of this device.
final class DatabaseFiles implements DatabaseOpener {
  DatabaseFiles({
    required this.keys,
    Future<Directory> Function()? directory,
    Random? random,
  }) : _directory = directory ?? getApplicationSupportDirectory,
       _random = random ?? Random.secure();

  static const _keyName = 'database_key';

  final KeyStore keys;
  final Future<Directory> Function() _directory;
  final Random _random;

  Future<File> file(String name) async =>
      File(p.join((await _directory()).path, '$name.db'));

  /// Opens [name] and proves that it can be read.
  @override
  Future<AppDatabase> open(String name) async {
    final target = await file(name);
    final key = await _key();
    final db = AppDatabase(
      NativeDatabase.createInBackground(
        target,
        setup: (raw) => unlockDatabase(raw, key),
      ),
    );
    try {
      await db.customSelect('SELECT count(*) FROM sqlite_schema').get();
      return db;
    } on Exception {
      await db.close();
      throw const DatabaseUnavailable(DatabaseProblem.unreadable);
    }
  }

  Future<String> _key() async {
    final directory = await _directory();
    await directory.create(recursive: true);
    final hasData = directory.listSync().any((f) => f.path.endsWith('.db'));
    final String? stored;
    try {
      stored = await keys.read(_keyName);
    } on Exception {
      // Android throws when the hardware key that wraps ours is gone.
      if (hasData) throw const DatabaseUnavailable(DatabaseProblem.keyLost);
      return _newKey();
    }
    if (hasData) {
      return stored ??
          (throw const DatabaseUnavailable(DatabaseProblem.keyLost));
    }
    // With no database, a stored key is left over from an earlier install: the
    // iOS keychain survives uninstalling. Never reuse it.
    return _newKey();
  }

  Future<String> _newKey() async {
    final key = [
      for (var i = 0; i < 32; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await keys.delete(_keyName);
    await keys.write(_keyName, key);
    return key;
  }

  /// Moves unreadable files aside for a fresh start. They are kept together
  /// with their key, because a specialist may still recover them.
  @override
  Future<void> setAside(DateTime now) async {
    final directory = await _directory();
    final target = Directory(
      p.join(directory.path, 'unreadable-${now.millisecondsSinceEpoch}'),
    );
    await target.create();
    try {
      if (await keys.read(_keyName) case final key?) {
        // The fresh start replaces the key under the usual name.
        await keys.write('${_keyName}_${now.millisecondsSinceEpoch}', key);
      }
    } on Exception {
      // The key is lost anyway. The files are still worth keeping.
    }
    for (final f in directory.listSync().whereType<File>()) {
      if (p.basename(f.path).contains('.db')) {
        await f.rename(p.join(target.path, p.basename(f.path)));
      }
    }
  }

  @override
  Future<void> delete(String name) async {
    final target = await file(name);
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final f = File('${target.path}$suffix');
      if (f.existsSync()) await f.delete();
    }
  }
}

/// Runs on the database isolate for each new connection.
void unlockDatabase(CommonDatabase raw, String hexKey) {
  // Without this check a build that fell back to plain SQLite would silently
  // ignore the key and write readable data.
  if (raw.select('PRAGMA cipher').isEmpty) {
    throw StateError('SQLite was built without encryption');
  }
  raw
    ..execute("PRAGMA key = 'raw:$hexKey'")
    ..execute('SELECT count(*) FROM sqlite_schema')
    ..execute('PRAGMA journal_mode = WAL')
    ..execute('PRAGMA synchronous = FULL');
}
