import 'package:drift/drift.dart';

import '../domain/calendar_date.dart';
import '../domain/entities.dart';
import '../domain/money.dart';
import '../domain/recurrence.dart';

part 'database.g.dart';

/// Stores a calendar date as `YYYY-MM-DD`, which also sorts correctly.
class DateConverter extends TypeConverter<CalendarDate, String> {
  const DateConverter();

  @override
  CalendarDate fromSql(String fromDb) => CalendarDate.parse(fromDb);

  @override
  String toSql(CalendarDate value) => value.toString();
}

const _maxAbs = 'BETWEEN -$maxAmountMinor AND $maxAmountMinor';

mixin _SoftDeleted on Table {
  TextColumn get id => text().withLength(min: 1, max: 64)();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AccountRow')
class Accounts extends Table with _SoftDeleted {
  TextColumn get name => text().withLength(min: 1, max: maxNameLength)();
  TextColumn get type => textEnum<AccountType>()();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  IntColumn get openingMinor => integer()();
  TextColumn get icon => text()();
  IntColumn get color => integer()();
  IntColumn get sortOrder => integer()();
  BoolColumn get archived => boolean()();

  @override
  List<String> get customConstraints => ['CHECK (opening_minor $_maxAbs)'];
}

@DataClassName('CategoryRow')
@TableIndex(name: 'categories_parent', columns: {#parentId})
class Categories extends Table with _SoftDeleted {
  TextColumn get name => text().withLength(min: 1, max: maxNameLength)();
  TextColumn get kind => textEnum<CategoryKind>()();
  TextColumn get parentId => text().nullable().references(Categories, #id)();
  TextColumn get icon => text()();
  IntColumn get color => integer()();
  IntColumn get sortOrder => integer()();

  @override
  List<String> get customConstraints => ['CHECK (parent_id <> id)'];
}

@DataClassName('TransactionRow')
@TableIndex.sql(
  'CREATE INDEX transactions_by_date ON transactions '
  '(date DESC, created_at DESC, id) WHERE deleted = 0',
)
@TableIndex.sql(
  'CREATE INDEX transactions_by_account ON transactions '
  '(account_id, date, minor) WHERE deleted = 0',
)
@TableIndex.sql(
  'CREATE INDEX transactions_by_receiver ON transactions '
  '(to_account_id, date, to_minor) '
  'WHERE deleted = 0 AND to_account_id IS NOT NULL',
)
@TableIndex(name: 'transactions_rule', columns: {#ruleId, #date})
class Transactions extends Table with _SoftDeleted {
  TextColumn get kind => textEnum<TransactionKind>()();
  TextColumn get date => text().map(const DateConverter())();
  TextColumn get accountId => text().references(Accounts, #id)();
  IntColumn get minor => integer()();
  TextColumn get toAccountId => text().nullable().references(Accounts, #id)();
  IntColumn get toMinor => integer().nullable()();
  TextColumn get payee => text().withLength(max: maxPayeeLength)();
  TextColumn get note => text().withLength(max: maxNoteLength)();
  TextColumn get ruleId => text().nullable().references(RecurringRules, #id)();
  IntColumn get createdAt => integer()();

  /// Payee, note and tags in lower case. SQLite only folds ASCII letters, so
  /// Cyrillic search needs the text lowered by Dart.
  TextColumn get searchText => text()();

  @override
  List<String> get customConstraints => [
    'CHECK (minor <> 0 AND minor $_maxAbs)',
    'CHECK (length(date) = 10)',
    "CHECK (CASE WHEN kind = 'transfer' "
        'THEN to_account_id IS NOT NULL AND to_account_id <> account_id '
        'AND minor < 0 AND to_minor > 0 AND to_minor $_maxAbs '
        'ELSE to_account_id IS NULL AND to_minor IS NULL END)',
  ];
}

@DataClassName('SplitRow')
@TableIndex(name: 'splits_category', columns: {#categoryId})
class TransactionSplits extends Table {
  TextColumn get transactionId =>
      text().references(Transactions, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get categoryId => text().references(Categories, #id)();
  IntColumn get minor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {transactionId, position};

  @override
  bool get withoutRowId => true;

  @override
  List<String> get customConstraints => [
    'CHECK (minor <> 0 AND minor $_maxAbs)',
  ];
}

@DataClassName('TagRow')
@TableIndex(name: 'tags_tag', columns: {#tag})
class TransactionTags extends Table {
  TextColumn get transactionId =>
      text().references(Transactions, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text().withLength(min: 1, max: maxTagLength)();

  @override
  Set<Column<Object>> get primaryKey => {transactionId, tag};

  @override
  bool get withoutRowId => true;
}

@DataClassName('BudgetRow')
class Budgets extends Table with _SoftDeleted {
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  BoolColumn get rollover => boolean()();
}

@DataClassName('BudgetLimitRow')
class BudgetLimits extends Table {
  TextColumn get budgetId =>
      text().references(Budgets, #id, onDelete: KeyAction.cascade)();
  TextColumn get fromDate => text().map(const DateConverter())();
  IntColumn get minor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {budgetId, fromDate};

  @override
  bool get withoutRowId => true;

  @override
  List<String> get customConstraints => [
    'CHECK (minor BETWEEN 0 AND $maxAmountMinor)',
  ];
}

@DataClassName('RuleRow')
class RecurringRules extends Table with _SoftDeleted {
  TextColumn get frequency => textEnum<Frequency>()();
  IntColumn get every => integer()();
  TextColumn get startDate => text().map(const DateConverter())();
  TextColumn get untilDate => text().nullable().map(const DateConverter())();
  IntColumn get maxCount => integer().nullable()();
  BoolColumn get automatic => boolean()();
  TextColumn get activeFrom => text().map(const DateConverter())();

  /// The transaction to create, as JSON. It is only ever read as a whole.
  TextColumn get template => text()();

  @override
  List<String> get customConstraints => [
    'CHECK (every BETWEEN 1 AND 999)',
    'CHECK (max_count IS NULL OR max_count > 0)',
  ];
}

@DataClassName('RateRow')
class ExchangeRates extends Table with _SoftDeleted {
  TextColumn get fromCurrency => text().withLength(min: 3, max: 3)();
  TextColumn get toCurrency => text().withLength(min: 3, max: 3)();
  TextColumn get date => text().map(const DateConverter())();
  IntColumn get value => integer()();
  IntColumn get scale => integer()();

  @override
  List<String> get customConstraints => [
    'CHECK (value > 0 AND value <= $maxAmountMinor)',
    'CHECK (scale BETWEEN 0 AND ${Rate.maxScale})',
    'CHECK (from_currency <> to_currency)',
  ];
}

/// Settings that belong to the data, such as the base currency. Device
/// preferences like the theme live in shared preferences instead.
@DataClassName('SettingRow')
class Settings extends Table with _SoftDeleted {
  TextColumn get value => text().withLength(max: 200)();
}

/// Unsaved form input. Kept in the database so that it is encrypted too.
@DataClassName('DraftRow')
class Drafts extends Table {
  TextColumn get key => text()();
  TextColumn get json => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Transactions,
    TransactionSplits,
    TransactionTags,
    Budgets,
    BudgetLimits,
    RecurringRules,
    ExchangeRates,
    Settings,
    Drafts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
