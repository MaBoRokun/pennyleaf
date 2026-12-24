import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/database.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/repositories/accounts_repository.dart';
import 'package:pennyleaf/data/repositories/categories_repository.dart';
import 'package:pennyleaf/data/repositories/files_repository.dart';
import 'package:pennyleaf/data/repositories/planning_repository.dart';
import 'package:pennyleaf/data/repositories/settings_repository.dart';
import 'package:pennyleaf/data/repositories/sync_repository.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/failure.dart';

final uah = Currency.of('UAH');
final usd = Currency.of('USD');

CalendarDate d(String text) => CalendarDate.parse(text);

/// Real repositories over a real in-memory SQLite database, with a clock and
/// IDs that the test controls.
final class World {
  World({DateTime? now, AppDatabase? database, this.operationPrefix})
    : now = now ?? DateTime(2026, 3, 15, 12),
      db =
          database ??
          AppDatabase(
            NativeDatabase.memory(
              setup: (raw) => raw.execute('PRAGMA foreign_keys = ON'),
            ),
          );

  DateTime now;
  int _next = 0;
  final AppDatabase db;

  /// Set for a device that syncs.
  final String? operationPrefix;
  int _operations = 0;
  late final store = RecordStore(
    db,
    // A valid UUID, because the real server insists on one.
    newOperationId: operationPrefix == null
        ? null
        : () =>
              '${operationPrefix.hashCode.toRadixString(16).padLeft(8, '0')}'
              '-0000-4000-8000-${'${_operations++}'.padLeft(12, '0')}',
  );
  DateTime clock() => now;
  CalendarDate get today => CalendarDate.of(now);
  String newId() => '${operationPrefix ?? 'id'}-${_next++}';

  late final accounts = AccountsRepository(store, clock: clock, newId: newId);
  late final categories = CategoriesRepository(
    store,
    clock: clock,
    newId: newId,
  );
  late final transactions = TransactionsRepository(
    store,
    clock: clock,
    newId: newId,
  );
  late final planning = PlanningRepository(
    store,
    clock: clock,
    newId: newId,
    transactions: transactions,
  );
  late final files = FilesRepository(
    store,
    clock: clock,
    newId: newId,
    transactions: transactions,
    backupIterations: 10,
  );
  late final sync = SyncRepository(store, clock: clock, newId: newId);
  late final settings = SettingsRepository(store, clock: clock, newId: newId);

  /// Base currency, default categories and two UAH accounts, `a` and `b`,
  /// and one USD account, `u`.
  Future<void> seed() async {
    ok(await settings.setUp(uah, 'en'));
    for (final (id, currency) in [('a', uah), ('b', uah), ('u', usd)]) {
      ok(await accounts.save(account(id, currency: currency)));
    }
  }

  Future<int> balance(String id) async => (await accounts.all())
      .firstWhere((a) => a.account.id == id)
      .balance
      .minor;

  Future<void> close() => db.close();
}

Account account(
  String id, {
  Currency? currency,
  int opening = 0,
  String? name,
}) => Account(
  id: id,
  name: name ?? 'Account $id',
  type: AccountType.cash,
  currency: currency ?? uah,
  openingMinor: opening,
);

Transaction expense(
  String id,
  int minor, {
  String date = '2026-03-10',
  String category = 'food',
  String accountId = 'a',
  List<SplitPart>? splits,
  String payee = '',
  String note = '',
  List<String> tags = const [],
  TransactionKind kind = TransactionKind.expense,
}) => Transaction(
  id: id,
  kind: kind,
  date: d(date),
  accountId: accountId,
  minor: minor,
  splits: splits ?? [(categoryId: category, minor: minor)],
  payee: payee,
  note: note,
  tags: tags,
);

Transaction transfer(
  String id,
  String from,
  String to,
  int minor, {
  int? received,
  String date = '2026-03-10',
}) => Transaction(
  id: id,
  kind: TransactionKind.transfer,
  date: d(date),
  accountId: from,
  minor: -minor,
  toAccountId: to,
  toMinor: received ?? minor,
);

T ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail('Unexpected ${failure.runtimeType}'),
};

F failed<F extends AppFailure>(Result<Object?> result) => switch (result) {
  Err(:final F failure) => failure,
  Err(:final failure) => fail('Got ${failure.runtimeType}, expected $F'),
  Ok() => fail('Succeeded, expected $F'),
};
