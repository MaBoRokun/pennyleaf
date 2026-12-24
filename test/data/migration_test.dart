import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/database.dart';

import '../generated_migrations/schema.dart';
import '../support/world.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final verifier = SchemaVerifier(GeneratedHelper());

  for (final from in GeneratedHelper.versions) {
    for (final to in GeneratedHelper.versions.where((v) => v > from)) {
      test('schema $from becomes schema $to', () async {
        final db = AppDatabase(await verifier.startAt(from));
        await verifier.migrateAndValidate(db, to);
        await db.close();
      });
    }
  }

  test('data of version 1 survives the upgrade', () async {
    final schema = await verifier.schemaAt(1);
    schema.rawDatabase.execute('''
      INSERT INTO accounts (id, name, type, currency, opening_minor, icon, color, sort_order, archived)
        VALUES ('a', 'Готівка', 'cash', 'UAH', 1000, 'wallet', 0, 0, 0);
      INSERT INTO categories (id, name, kind, icon, color, sort_order)
        VALUES ('food', 'Їжа', 'expense', 'food', 0, 0);
      INSERT INTO transactions (id, kind, date, account_id, minor, payee, note, created_at, search_text)
        VALUES ('t', 'expense', '2026-02-28', 'a', -250, 'Shop', '', 1, 'shop');
      INSERT INTO transaction_splits VALUES ('t', 0, 'food', -250);
      INSERT INTO transaction_tags VALUES ('t', 'x');
    ''');
    final w = World(database: AppDatabase(schema.newConnection()));
    expect(await w.balance('a'), 750);
    final t = (await w.transactions.find('t'))!;
    expect((t.payee, t.splits.single.minor), ('Shop', -250));
    expect(t.tags, ['x']);
    ok(await w.transactions.save(expense('new', -50)));
    expect(await w.balance('a'), 700);
    expect(await w.sync.conflicts(), isEmpty);
    await w.close();
  });
}
