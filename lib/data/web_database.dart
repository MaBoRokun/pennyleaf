import 'package:drift/wasm.dart';

import 'database.dart';
import 'database_opener.dart';

/// Browser storage for the demo. It is not encrypted and must only ever hold
/// sample data. GitHub Pages sends no cross-origin isolation headers, so drift
/// picks IndexedDB or a shared worker instead of its fastest storage.
final class WebDatabases implements DatabaseOpener {
  const WebDatabases();

  @override
  Future<AppDatabase> open(String name) async {
    final result = await WasmDatabase.open(
      databaseName: name,
      sqlite3Uri: Uri.parse('sqlite3.wasm'),
      driftWorkerUri: Uri.parse('drift_worker.js'),
    );
    return AppDatabase(result.resolvedExecutor);
  }

  @override
  Future<void> setAside(DateTime now) async {}

  @override
  Future<void> delete(String name) async {}
}
