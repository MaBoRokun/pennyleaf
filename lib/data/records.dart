import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/budget.dart';
import '../domain/calendar_date.dart';
import '../domain/currency.dart';
import '../domain/entities.dart';
import '../domain/money.dart';
import '../domain/recurrence.dart';
import 'database.dart';

/// A setting stored with the data. See [Settings].
final class Setting {
  const Setting(this.key, this.value);
  final String key;
  final String value;
}

/// Every kind of user record, listed so that parents come before children.
/// Backup writes them in this order and sync sends them in this order.
enum RecordType {
  setting,
  account,
  category,
  rate,
  budget,
  rule,
  transaction;

  static RecordType of(Object value) => switch (value) {
    Setting() => setting,
    Account() => account,
    Category() => category,
    ExchangeRate() => rate,
    Budget() => budget,
    RecurringRule() => rule,
    Transaction() => transaction,
    _ => throw ArgumentError.value(value, 'value', 'Not a record'),
  };
}

typedef Json = Map<String, Object?>;

/// The server checks IDs with the same pattern.
bool isValidRecordId(String id) =>
    RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id);

String recordId(Object value) => switch (value) {
  Setting(:final key) => key,
  Account(:final id) ||
  Category(:final id) ||
  ExchangeRate(:final id) ||
  Budget(:final id) ||
  RecurringRule(:final id) ||
  Transaction(:final id) => id,
  _ => throw ArgumentError.value(value, 'value', 'Not a record'),
};

/// The wire form shared by backup and sync. It does not contain the ID.
Json recordToJson(Object value) => switch (value) {
  Setting() => {'value': value.value},
  Account() => {
    'name': value.name,
    'type': value.type.name,
    'currency': value.currency.code,
    'openingMinor': value.openingMinor,
    'icon': value.icon,
    'color': value.color,
    'sortOrder': value.sortOrder,
    'archived': value.archived,
  },
  Category() => {
    'name': value.name,
    'kind': value.kind.name,
    'parentId': value.parentId,
    'icon': value.icon,
    'color': value.color,
    'sortOrder': value.sortOrder,
  },
  ExchangeRate() => {
    'from': value.from.code,
    'to': value.to.code,
    'date': '${value.date}',
    'value': value.rate.value,
    'scale': value.rate.scale,
  },
  Budget() => {
    'categoryId': value.categoryId,
    'currency': value.currencyCode,
    'rollover': value.rollover,
    'limits': [
      for (final l in value.limits) {'from': '${l.from}', 'minor': l.minor},
    ],
  },
  RecurringRule() => {
    'frequency': value.schedule.frequency.name,
    'interval': value.schedule.interval,
    'start': '${value.schedule.start}',
    'until': value.schedule.until?.toString(),
    'count': value.schedule.count,
    'automatic': value.automatic,
    'activeFrom': '${value.activeFrom}',
    'template': recordToJson(value.template),
  },
  Transaction() => {
    'kind': value.kind.name,
    'date': '${value.date}',
    'accountId': value.accountId,
    'minor': value.minor,
    'toAccountId': value.toAccountId,
    'toMinor': value.toMinor,
    'splits': [
      for (final s in value.splits)
        {'categoryId': s.categoryId, 'minor': s.minor},
    ],
    'payee': value.payee,
    'note': value.note,
    'tags': value.tags,
    'ruleId': value.ruleId,
    'createdAt': value.createdAt,
  },
  _ => throw ArgumentError.value(value, 'value', 'Not a record'),
};

/// Reads the wire form. Throws [FormatException] for anything malformed, so
/// callers handle one error type for damaged or hostile input.
Object recordFromJson(RecordType type, String id, Json json) {
  if (!isValidRecordId(id)) throw FormatException('Bad ID in ${type.name}');
  try {
    return _fromJson(type, id, json);
  } on TypeError {
    throw FormatException('Wrong field type in ${type.name}');
  } on ArgumentError {
    throw FormatException('Wrong value in ${type.name}');
  }
}

Object _fromJson(RecordType type, String id, Json json) => switch (type) {
  RecordType.setting => Setting(id, json['value']! as String),
  RecordType.account => Account(
    id: id,
    name: json['name']! as String,
    type: AccountType.values.byName(json['type']! as String),
    currency: Currency.of(json['currency']! as String),
    openingMinor: json['openingMinor']! as int,
    icon: json['icon']! as String,
    color: json['color']! as int,
    sortOrder: json['sortOrder']! as int,
    archived: json['archived']! as bool,
  ),
  RecordType.category => Category(
    id: id,
    name: json['name']! as String,
    kind: CategoryKind.values.byName(json['kind']! as String),
    parentId: json['parentId'] as String?,
    icon: json['icon']! as String,
    color: json['color']! as int,
    sortOrder: json['sortOrder']! as int,
  ),
  RecordType.rate => ExchangeRate(
    from: Currency.of(json['from']! as String),
    to: Currency.of(json['to']! as String),
    date: CalendarDate.parse(json['date']! as String),
    rate: Rate(json['value']! as int, json['scale']! as int),
  ),
  RecordType.budget => Budget(
    id: id,
    categoryId: json['categoryId'] as String?,
    currencyCode: Currency.of(json['currency']! as String).code,
    rollover: json['rollover']! as bool,
    limits: [
      for (final l in (json['limits']! as List<Object?>).cast<Json>())
        (
          from: CalendarDate.parse(l['from']! as String),
          minor: l['minor']! as int,
        ),
    ],
  ),
  RecordType.rule => RecurringRule(
    id: id,
    schedule: Schedule(
      frequency: Frequency.values.byName(json['frequency']! as String),
      interval: json['interval']! as int,
      start: CalendarDate.parse(json['start']! as String),
      until: switch (json['until']) {
        final String text => CalendarDate.parse(text),
        _ => null,
      },
      count: json['count'] as int?,
    ),
    automatic: json['automatic']! as bool,
    activeFrom: CalendarDate.parse(json['activeFrom']! as String),
    template: _fromJson(
      RecordType.transaction,
      '',
      json['template']! as Json,
    ) as Transaction,
  ),
  RecordType.transaction => Transaction(
    id: id,
    kind: TransactionKind.values.byName(json['kind']! as String),
    date: CalendarDate.parse(json['date']! as String),
    accountId: json['accountId']! as String,
    minor: json['minor']! as int,
    toAccountId: json['toAccountId'] as String?,
    toMinor: json['toMinor'] as int?,
    splits: [
      for (final s in (json['splits']! as List<Object?>).cast<Json>())
        (categoryId: s['categoryId']! as String, minor: s['minor']! as int),
    ],
    payee: json['payee']! as String,
    note: json['note']! as String,
    tags: (json['tags']! as List<Object?>).cast<String>().toList(),
    ruleId: json['ruleId'] as String?,
    createdAt: json['createdAt']! as int,
  ),
};

typedef StoredRecord = ({Object value, bool deleted});

/// The only code that writes user records. Repositories, backup and sync all
/// go through it, inside a transaction they open themselves.
final class RecordStore {
  RecordStore(this.db, {this.newOperationId});

  final AppDatabase db;

  /// Set for databases that sync. Every change then also adds an outbox entry
  /// in the same transaction.
  final String Function()? newOperationId;

  /// Inserts or replaces one record together with its child rows.
  ///
  /// [generated] marks records that every device creates for itself, such as
  /// default categories: they never replace what the server already has.
  Future<void> put(
    Object value, {
    bool deleted = false,
    bool generated = false,
  }) async {
    await write(value, deleted: deleted);
    await _track(value, generated: generated);
  }

  Future<void> _track(Object value, {required bool generated}) async {
    if (newOperationId == null) return;
    final type = RecordType.of(value).name;
    final id = recordId(value);
    final unsent =
        await (db.select(db.outbox)..where(
              (o) =>
                  o.type.equals(type) &
                  o.recordId.equals(id) &
                  o.sentPayload.isNull(),
            ))
            .getSingleOrNull();
    if (unsent == null) {
      await db.into(db.outbox).insert(_outboxRow(value, generated: generated));
    } else {
      // The data is read when it is sent, so one entry covers many edits.
      await (db.update(
        db.outbox,
      )..where((o) => o.seq.equals(unsent.seq))).write(
        OutboxCompanion(
          generated: Value(unsent.generated && generated),
          problem: const Value(null),
        ),
      );
    }
  }

  OutboxCompanion _outboxRow(Object value, {required bool generated}) {
    final type = RecordType.of(value);
    return OutboxCompanion.insert(
      operationId: newOperationId!(),
      type: type.name,
      recordId: recordId(value),
      priority: type.index,
      generated: generated,
    );
  }

  /// Writes the rows only, without telling the sync engine.
  Future<void> write(Object value, {required bool deleted}) async {
    final [row, ...children] = _rows(value, deleted);
    // Not INSERT OR REPLACE: that deletes the row first, and deleting cascades.
    await db.into(row.table).insertOnConflictUpdate(row.values);
    switch (value) {
      case Budget(:final id):
        await (db.delete(
          db.budgetLimits,
        )..where((l) => l.budgetId.equals(id))).go();
      case Transaction(:final id):
        await (db.delete(
          db.transactionSplits,
        )..where((s) => s.transactionId.equals(id))).go();
        await (db.delete(
          db.transactionTags,
        )..where((t) => t.transactionId.equals(id))).go();
    }
    for (final child in children) {
      await db.into(child.table).insert(child.values);
    }
  }

  /// Fast path for records that do not exist yet: import, restore and samples.
  Future<void> insertAll(List<StoredRecord> records) => db.batch((batch) {
    for (final record in records) {
      for (final row in _rows(record.value, record.deleted)) {
        batch.insert(row.table, row.values);
      }
      if (newOperationId != null) {
        batch.insert(db.outbox, _outboxRow(record.value, generated: false));
      }
    }
  });

  /// Replaces the whole content, for restoring a backup.
  Future<void> replaceAll(Map<RecordType, List<StoredRecord>> records) async {
    if (newOperationId == null) {
      await clear();
      for (final type in RecordType.values) {
        await insertAll(records[type]!);
      }
      return;
    }
    // Other devices have to learn what is gone, so rows are marked as deleted
    // instead of removed.
    for (final type in RecordType.values) {
      final kept = {for (final r in records[type]!) recordId(r.value)};
      for (final r in records[type]!) {
        await put(r.value, deleted: r.deleted);
      }
      for (final old in await list(type)) {
        if (!old.deleted && !kept.contains(recordId(old.value))) {
          await put(old.value, deleted: true);
        }
      }
    }
  }

  /// Removes every record, children first. Never use it on a database that
  /// syncs: the other devices would not hear about it.
  Future<void> clear() async {
    for (final table in <TableInfo<Table, Object?>>[
      db.transactionTags,
      db.transactionSplits,
      db.transactions,
      db.recurringRules,
      db.budgetLimits,
      db.budgets,
      db.exchangeRates,
    ]) {
      await db.delete(table).go();
    }
    await (db.delete(db.categories)..where((c) => c.parentId.isNotNull())).go();
    await db.delete(db.categories).go();
    await db.delete(db.accounts).go();
    await db.delete(db.settings).go();
  }

  /// The row of a record, followed by its child rows.
  List<_Row> _rows(Object value, bool deleted) => switch (value) {
    Setting() => [
      (
        table: db.settings,
        values: SettingsCompanion.insert(
          id: value.key,
          value: value.value,
          deleted: Value(deleted),
        ),
      ),
    ],
    Account() => [
      (
        table: db.accounts,
        values: AccountsCompanion.insert(
          id: value.id,
          name: value.name,
          type: value.type,
          currency: value.currency.code,
          openingMinor: value.openingMinor,
          icon: value.icon,
          color: value.color,
          sortOrder: value.sortOrder,
          archived: value.archived,
          deleted: Value(deleted),
        ),
      ),
    ],
    Category() => [
      (
        table: db.categories,
        values: CategoriesCompanion.insert(
          id: value.id,
          name: value.name,
          kind: value.kind,
          parentId: Value(value.parentId),
          icon: value.icon,
          color: value.color,
          sortOrder: value.sortOrder,
          deleted: Value(deleted),
        ),
      ),
    ],
    ExchangeRate() => [
      (
        table: db.exchangeRates,
        values: ExchangeRatesCompanion.insert(
          id: value.id,
          fromCurrency: value.from.code,
          toCurrency: value.to.code,
          date: value.date,
          value: value.rate.value,
          scale: value.rate.scale,
          deleted: Value(deleted),
        ),
      ),
    ],
    Budget() => [
      (
        table: db.budgets,
        values: BudgetsCompanion.insert(
          id: value.id,
          categoryId: Value(value.categoryId),
          currency: value.currencyCode,
          rollover: value.rollover,
          deleted: Value(deleted),
        ),
      ),
      for (final limit in value.limits)
        (
          table: db.budgetLimits,
          values: BudgetLimitsCompanion.insert(
            budgetId: value.id,
            fromDate: limit.from,
            minor: limit.minor,
          ),
        ),
    ],
    RecurringRule(:final schedule) => [
      (
        table: db.recurringRules,
        values: RecurringRulesCompanion.insert(
          id: value.id,
          frequency: schedule.frequency,
          every: schedule.interval,
          startDate: schedule.start,
          untilDate: Value(schedule.until),
          maxCount: Value(schedule.count),
          automatic: value.automatic,
          activeFrom: value.activeFrom,
          template: jsonEncode(recordToJson(value.template)),
          deleted: Value(deleted),
        ),
      ),
    ],
    Transaction() => [
      (
        table: db.transactions,
        values: TransactionsCompanion.insert(
          id: value.id,
          kind: value.kind,
          date: value.date,
          accountId: value.accountId,
          minor: value.minor,
          toAccountId: Value(value.toAccountId),
          toMinor: Value(value.toMinor),
          payee: value.payee,
          note: value.note,
          ruleId: Value(value.ruleId),
          createdAt: value.createdAt,
          searchText: [
            value.payee,
            value.note,
            ...value.tags,
          ].join('\n').toLowerCase(),
          deleted: Value(deleted),
        ),
      ),
      for (final (i, split) in value.splits.indexed)
        (
          table: db.transactionSplits,
          values: TransactionSplitsCompanion.insert(
            transactionId: value.id,
            position: i,
            categoryId: split.categoryId,
            minor: split.minor,
          ),
        ),
      for (final tag in value.tags.toSet())
        (
          table: db.transactionTags,
          values: TransactionTagsCompanion.insert(
            transactionId: value.id,
            tag: tag,
          ),
        ),
    ],
    _ => throw ArgumentError.value(value, 'value', 'Not a record'),
  };

  Future<StoredRecord?> get(RecordType type, String id) async {
    final records = await list(type, ids: [id]);
    return records.firstOrNull;
  }

  /// Reads whole records, in ID order. Deleted ones are included.
  Future<List<StoredRecord>> list(RecordType type, {List<String>? ids}) async {
    Expression<bool> match(_SoftDeletedColumns t) =>
        ids == null ? const Constant(true) : t.id.isIn(ids);
    switch (type) {
      case RecordType.setting:
        final rows =
            await (db.select(db.settings)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([(t) => OrderingTerm(expression: t.id)]))
                .get();
        return [
          for (final r in rows)
            (value: Setting(r.id, r.value), deleted: r.deleted),
        ];
      case RecordType.account:
        final rows =
            await (db.select(db.accounts)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([(t) => OrderingTerm(expression: t.id)]))
                .get();
        return [
          for (final r in rows) (value: accountFromRow(r), deleted: r.deleted),
        ];
      case RecordType.category:
        // Parents first, so that a restore never breaks the foreign key.
        final rows =
            await (db.select(db.categories)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([
                    (t) => OrderingTerm(expression: t.parentId.isNotNull()),
                    (t) => OrderingTerm(expression: t.id),
                  ]))
                .get();
        return [
          for (final r in rows) (value: categoryFromRow(r), deleted: r.deleted),
        ];
      case RecordType.rate:
        final rows =
            await (db.select(db.exchangeRates)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([(t) => OrderingTerm(expression: t.id)]))
                .get();
        return [
          for (final r in rows) (value: rateFromRow(r), deleted: r.deleted),
        ];
      case RecordType.budget:
        final rows =
            await (db.select(db.budgets)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([(t) => OrderingTerm(expression: t.id)]))
                .get();
        final limits = await _limits(ids);
        return [
          for (final r in rows)
            (value: _budget(r, limits[r.id]), deleted: r.deleted),
        ];
      case RecordType.rule:
        final rows =
            await (db.select(db.recurringRules)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([(t) => OrderingTerm(expression: t.id)]))
                .get();
        return [
          for (final r in rows) (value: ruleFromRow(r), deleted: r.deleted),
        ];
      case RecordType.transaction:
        final rows =
            await (db.select(db.transactions)
                  ..where((t) => match((id: t.id)))
                  ..orderBy([(t) => OrderingTerm(expression: t.id)]))
                .get();
        final values = await assemble(rows, all: ids == null);
        return [
          for (final (i, r) in rows.indexed)
            (value: values[i], deleted: r.deleted),
        ];
    }
  }

  Future<List<Budget>> budgets() async {
    final rows = await (db.select(
      db.budgets,
    )..where((b) => b.deleted.not())).get();
    final limits = await _limits(null);
    return [for (final r in rows) _budget(r, limits[r.id])];
  }

  Future<Map<String, List<BudgetLimit>>> _limits(List<String>? ids) async {
    final query = db.select(db.budgetLimits)
      ..orderBy([(l) => OrderingTerm(expression: l.fromDate)]);
    if (ids != null) query.where((l) => l.budgetId.isIn(ids));
    final result = <String, List<BudgetLimit>>{};
    for (final l in await query.get()) {
      (result[l.budgetId] ??= []).add((from: l.fromDate, minor: l.minor));
    }
    return result;
  }

  Budget _budget(BudgetRow r, List<BudgetLimit>? limits) => Budget(
    id: r.id,
    categoryId: r.categoryId,
    currencyCode: r.currency,
    rollover: r.rollover,
    limits: limits ?? const [],
  );

  /// Adds splits and tags to transaction rows, keeping their order. [all]
  /// reads the child tables once instead of looking up each ID.
  Future<List<Transaction>> assemble(
    List<TransactionRow> rows, {
    bool all = false,
  }) async {
    final splits = <String, List<SplitPart>>{};
    final tags = <String, List<String>>{};
    // SQLite limits the number of variables in one statement.
    const chunk = 500;
    for (var i = 0; i < rows.length; i += all ? rows.length : chunk) {
      final ids = all ? null : [for (final r in rows.skip(i).take(chunk)) r.id];
      final splitQuery = db.select(db.transactionSplits)
        ..orderBy([(s) => OrderingTerm(expression: s.position)]);
      final tagQuery = db.select(db.transactionTags)
        ..orderBy([(t) => OrderingTerm(expression: t.tag)]);
      if (ids != null) {
        splitQuery.where((s) => s.transactionId.isIn(ids));
        tagQuery.where((t) => t.transactionId.isIn(ids));
      }
      for (final s in await splitQuery.get()) {
        (splits[s.transactionId] ??= []).add((
          categoryId: s.categoryId,
          minor: s.minor,
        ));
      }
      for (final t in await tagQuery.get()) {
        (tags[t.transactionId] ??= []).add(t.tag);
      }
    }
    return [
      for (final r in rows)
        Transaction(
          id: r.id,
          kind: r.kind,
          date: r.date,
          accountId: r.accountId,
          minor: r.minor,
          toAccountId: r.toAccountId,
          toMinor: r.toMinor,
          splits: splits[r.id] ?? const [],
          payee: r.payee,
          note: r.note,
          tags: tags[r.id] ?? const [],
          ruleId: r.ruleId,
          createdAt: r.createdAt,
        ),
    ];
  }
}

typedef _Row = ({TableInfo<Table, Object?> table, Insertable<Object?> values});

typedef _SoftDeletedColumns = ({GeneratedColumn<String> id});

Account accountFromRow(AccountRow r) => Account(
  id: r.id,
  name: r.name,
  type: r.type,
  currency: Currency.of(r.currency),
  openingMinor: r.openingMinor,
  icon: r.icon,
  color: r.color,
  sortOrder: r.sortOrder,
  archived: r.archived,
  deleted: r.deleted,
);

Category categoryFromRow(CategoryRow r) => Category(
  id: r.id,
  name: r.name,
  kind: r.kind,
  parentId: r.parentId,
  icon: r.icon,
  color: r.color,
  sortOrder: r.sortOrder,
  deleted: r.deleted,
);

ExchangeRate rateFromRow(RateRow r) => ExchangeRate(
  from: Currency.of(r.fromCurrency),
  to: Currency.of(r.toCurrency),
  date: r.date,
  rate: Rate(r.value, r.scale),
);

RecurringRule ruleFromRow(RuleRow r) => RecurringRule(
  id: r.id,
  schedule: Schedule(
    frequency: r.frequency,
    interval: r.every,
    start: r.startDate,
    until: r.untilDate,
    count: r.maxCount,
  ),
  automatic: r.automatic,
  activeFrom: r.activeFrom,
  template: recordFromJson(
    RecordType.transaction,
    r.id,
    jsonDecode(r.template) as Json,
  ) as Transaction,
);
