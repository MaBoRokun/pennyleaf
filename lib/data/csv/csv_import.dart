import '../../domain/amount_input.dart';
import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import 'csv_codec.dart';
import 'csv_export.dart';

enum CsvField { date, amount, payee, note, category, account, currency, tags }

enum DateOrder { yearMonthDay, dayMonthYear, monthDayYear }

/// How to read a file from another program.
final class CsvMapping {
  const CsvMapping({
    required this.columns,
    required this.dateOrder,
    required this.decimalComma,
    required this.hasHeader,
    this.positiveIsSpending = false,
  });

  final Map<CsvField, int> columns;
  final DateOrder dateOrder;
  final bool decimalComma;
  final bool hasHeader;
  final bool positiveIsSpending;

  CsvMapping copyWith({
    Map<CsvField, int>? columns,
    DateOrder? dateOrder,
    bool? decimalComma,
    bool? hasHeader,
    bool? positiveIsSpending,
  }) => CsvMapping(
    columns: columns ?? this.columns,
    dateOrder: dateOrder ?? this.dateOrder,
    decimalComma: decimalComma ?? this.decimalComma,
    hasHeader: hasHeader ?? this.hasHeader,
    positiveIsSpending: positiveIsSpending ?? this.positiveIsSpending,
  );
}

/// First reading of a file. More than one date order means that the file does
/// not settle the question, and the user has to.
final class CsvInspection {
  const CsvInspection({
    required this.rows,
    required this.isOwnExport,
    required this.suggestion,
    required this.dateOrders,
  });

  final List<CsvRow> rows;
  final bool isOwnExport;
  final CsvMapping suggestion;
  final Set<DateOrder> dateOrders;
}

CsvInspection inspectCsv(String text) {
  final rows = parseCsv(text, detectDelimiter(text));
  final first = rows.isEmpty ? const <String>[] : rows.first.cells;
  final own =
      first.length == exportHeader.length &&
      [for (final (i, h) in exportHeader.indexed) first[i] == h]
          .every((b) => b);
  final columns = _guessColumns(first);
  final hasHeader = columns.isNotEmpty;
  final body = hasHeader ? rows.skip(1).toList() : rows;
  Iterable<String> cells(CsvField field) => columns[field] == null
      ? const []
      : body.map((r) => _cell(r, columns[field]!)).where((c) => c.isNotEmpty);
  final orders = possibleDateOrders(cells(CsvField.date));
  return CsvInspection(
    rows: rows,
    isOwnExport: own,
    dateOrders: orders,
    suggestion: CsvMapping(
      columns: columns,
      dateOrder: orders.firstOrNull ?? DateOrder.yearMonthDay,
      decimalComma: _usesDecimalComma(cells(CsvField.amount)),
      hasHeader: hasHeader,
    ),
  );
}

const _headerWords = {
  CsvField.date: ['date', 'дата'],
  CsvField.amount: ['amount', 'sum', 'сума', 'total'],
  CsvField.payee: ['payee', 'description', 'merchant', 'опис', 'отримувач'],
  CsvField.note: ['note', 'comment', 'memo', 'нотат', 'коментар', 'приміт'],
  CsvField.category: ['category', 'категорія'],
  CsvField.account: ['account', 'рахунок', 'card', 'картка'],
  CsvField.currency: ['currency', 'валюта'],
  CsvField.tags: ['tag', 'label', 'мітк', 'тег'],
};

Map<CsvField, int> _guessColumns(List<String> header) {
  final result = <CsvField, int>{};
  for (final MapEntry(key: field, value: words) in _headerWords.entries) {
    final index = header.indexWhere((h) {
      final name = h.toLowerCase();
      return words.any(name.contains);
    });
    if (index >= 0 && !result.containsValue(index)) result[field] = index;
  }
  return result;
}

String _cell(CsvRow row, int column) =>
    column < row.cells.length ? row.cells[column].trim() : '';

/// Every order in which all of [values] are real dates. `03/04/2026` fits two.
Set<DateOrder> possibleDateOrders(Iterable<String> values) {
  final possible = DateOrder.values.toSet();
  var seen = false;
  for (final value in values) {
    seen = true;
    possible.removeWhere((order) => parseDate(value, order) == null);
    if (possible.isEmpty) break;
  }
  return seen ? possible : {};
}

CalendarDate? parseDate(String text, DateOrder order) {
  // A time after the date is ignored: `2026-03-04T10:15` or `04.03.2026 10:15`.
  final match = RegExp(
    r'^(\d{1,4})[./\- ](\d{1,2})[./\- ](\d{1,4})(?:[T ,].*)?$',
  ).firstMatch(text.trim());
  if (match == null) return null;
  final (a, b, c) = (match[1]!, match[2]!, match[3]!);
  final (year, month, day) = switch (order) {
    DateOrder.yearMonthDay => (a, b, c),
    DateOrder.dayMonthYear => (c, b, a),
    DateOrder.monthDayYear => (c, a, b),
  };
  final fullYear = switch (year.length) {
    4 => year,
    2 => '20$year',
    _ => null,
  };
  if (fullYear == null || day.length > 2 || month.length > 2) return null;
  // A two-digit year first is not a format that anyone exports.
  if (order == DateOrder.yearMonthDay && year.length == 2) return null;
  return CalendarDate.tryParse(
    '$fullYear-${month.padLeft(2, '0')}-${day.padLeft(2, '0')}',
  );
}

bool _usesDecimalComma(Iterable<String> values) {
  for (final v in values) {
    if (RegExp(r',\d{1,2}\D*$').hasMatch(v)) return true;
    if (RegExp(r'\.\d{1,2}\D*$').hasMatch(v)) return false;
  }
  return false;
}

enum CsvProblem {
  badDate,
  badAmount,
  zeroAmount,
  badCurrency,
  currencyMismatch,
  incompleteRow,
  textTooLong,
}

/// Everything an import would do. Nothing is written until it is committed.
final class CsvPlan {
  const CsvPlan({
    required this.transactions,
    required this.newAccounts,
    required this.newCategories,
    required this.duplicates,
    required this.problems,
  });

  /// New entries, without [duplicates].
  final List<Transaction> transactions;
  final List<Account> newAccounts;
  final List<Category> newCategories;

  /// Entries that match an existing one.
  final List<Transaction> duplicates;
  final List<({int line, CsvProblem problem})> problems;
}

/// What the plan needs to know about existing data. Plain values, so it can be
/// sent to another isolate.
final class CsvContext {
  const CsvContext({
    required this.accounts,
    required this.categories,
    required this.existing,
    required this.targetAccountId,
    required this.idPrefix,
    required this.now,
  });

  final List<Account> accounts;
  final List<Category> categories;
  final List<Transaction> existing;

  /// Used for rows that do not name an account.
  final String targetAccountId;

  /// Makes the IDs of this import unique; rows are numbered after it.
  final String idPrefix;
  final int now;
}

CsvPlan planImport(
  CsvInspection file,
  CsvMapping mapping,
  CsvContext context,
) => file.isOwnExport
    ? _Planner(context).ownExport(file.rows)
    : _Planner(context).foreign(file.rows, mapping);

final class _RowProblem implements Exception {
  const _RowProblem(this.problem);
  final CsvProblem problem;
}

final class _Planner {
  _Planner(this.context) {
    for (final a in context.accounts) {
      _accounts[a.name.toLowerCase()] ??= a;
    }
    for (final c in context.categories.where((c) => !c.deleted)) {
      _categories[(c.kind, c.name.toLowerCase())] ??= c;
    }
    for (final t in context.existing) {
      _known[_fingerprint(t)] = (_known[_fingerprint(t)] ?? 0) + 1;
      _knownIds.add(t.id);
    }
  }

  final CsvContext context;
  final _accounts = <String, Account>{};
  final _categories = <(CategoryKind, String), Category>{};
  final _known = <Object, int>{};
  final _knownIds = <String>{};
  final _newAccounts = <Account>[];
  final _newCategories = <Category>[];
  final _transactions = <Transaction>[];
  final _duplicates = <Transaction>[];
  final _problems = <({int line, CsvProblem problem})>[];
  var _nextId = 0;

  String _id() => '${context.idPrefix}-${_nextId++}';

  static Object _fingerprint(Transaction t) =>
      (t.date, t.accountId, t.minor, t.toAccountId, t.payee.toLowerCase());

  CsvPlan _plan() => CsvPlan(
    transactions: _transactions,
    newAccounts: _newAccounts,
    newCategories: _newCategories,
    duplicates: _duplicates,
    problems: _problems,
  );

  /// Two equal coffees on one day are two entries. Only as many rows as
  /// already exist count as duplicates.
  void _add(Transaction t) {
    final left = _known[_fingerprint(t)] ?? 0;
    if (left > 0 || _knownIds.contains(t.id)) {
      if (left > 0) _known[_fingerprint(t)] = left - 1;
      _duplicates.add(t);
    } else {
      _transactions.add(t);
    }
  }

  void _guard(int line, void Function() body) {
    try {
      body();
    } on _RowProblem catch (e) {
      _problems.add((line: line, problem: e.problem));
    }
  }

  Account _account(String name, Currency? currency) {
    final target = context.accounts
        .where((a) => a.id == context.targetAccountId)
        .firstOrNull;
    final known = name.isEmpty ? target : _accounts[name.toLowerCase()];
    if (known != null) {
      if (currency != null && known.currency != currency) {
        throw const _RowProblem(CsvProblem.currencyMismatch);
      }
      return known;
    }
    if (name.isEmpty) throw const _RowProblem(CsvProblem.incompleteRow);
    if (name.length > maxNameLength) {
      throw const _RowProblem(CsvProblem.textTooLong);
    }
    final account = Account(
      id: _id(),
      name: name,
      type: AccountType.card,
      currency:
          currency ??
          target?.currency ??
          (throw const _RowProblem(CsvProblem.badCurrency)),
      sortOrder: context.accounts.length + _newAccounts.length,
    );
    _accounts[name.toLowerCase()] = account;
    _newAccounts.add(account);
    return account;
  }

  String _category(String name, CategoryKind kind) {
    if (name.isEmpty) {
      return kind == CategoryKind.expense ? 'other' : 'other_income';
    }
    if (name.length > maxNameLength) {
      throw const _RowProblem(CsvProblem.textTooLong);
    }
    final key = (kind, name.toLowerCase());
    if (_categories[key] case final known?) return known.id;
    final category = Category(
      id: _id(),
      name: name,
      kind: kind,
      color: 9,
      sortOrder: 1000 + _newCategories.length,
    );
    _categories[key] = category;
    _newCategories.add(category);
    return category.id;
  }

  Currency? _currency(String code) => code.isEmpty
      ? null
      : Currency.tryOf(code) ??
            (throw const _RowProblem(CsvProblem.badCurrency));

  static List<String> _tags(String text) => [
    for (final tag in text.split(RegExp('[;,]')))
      if (tag.trim().isNotEmpty) tag.trim(),
  ];

  void _validate(Transaction t) {
    switch (validateTransaction(t)) {
      case null:
        return;
      case TransactionProblem.zeroAmount:
        throw const _RowProblem(CsvProblem.zeroAmount);
      case TransactionProblem.textTooLong:
        throw const _RowProblem(CsvProblem.textTooLong);
      case TransactionProblem.amountTooLarge:
        throw const _RowProblem(CsvProblem.badAmount);
      case _:
        throw const _RowProblem(CsvProblem.incompleteRow);
    }
  }

  CsvPlan foreign(List<CsvRow> rows, CsvMapping mapping) {
    String cell(CsvRow row, CsvField field) => switch (mapping.columns[field]) {
      final int column => _cell(row, column),
      null => '',
    };
    for (final row in rows.skip(mapping.hasHeader ? 1 : 0)) {
      _guard(row.line, () {
        final date =
            parseDate(cell(row, CsvField.date), mapping.dateOrder) ??
            (throw const _RowProblem(CsvProblem.badDate));
        final account = _account(
          cell(row, CsvField.account),
          _currency(cell(row, CsvField.currency)),
        );
        final parsed = parseAmount(
          cell(row, CsvField.amount),
          account.currency,
          groupSeparator: mapping.decimalComma ? '.' : ',',
        );
        if (parsed is! AmountValue) {
          throw const _RowProblem(CsvProblem.badAmount);
        }
        final minor = mapping.positiveIsSpending ? -parsed.minor : parsed.minor;
        final kind = minor > 0 ? CategoryKind.income : CategoryKind.expense;
        final t = Transaction(
          id: _id(),
          kind: minor > 0 ? TransactionKind.income : TransactionKind.expense,
          date: date,
          accountId: account.id,
          minor: minor,
          splits: [
            (
              categoryId: _category(cell(row, CsvField.category), kind),
              minor: minor,
            ),
          ],
          payee: cell(row, CsvField.payee),
          note: cell(row, CsvField.note),
          tags: _tags(cell(row, CsvField.tags)),
          createdAt: context.now + _nextId,
        );
        _validate(t);
        _add(t);
      });
    }
    return _plan();
  }

  CsvPlan ownExport(List<CsvRow> rows) {
    for (var i = 1; i < rows.length;) {
      final first = rows[i];
      var end = i + 1;
      while (end < rows.length && _sameId(rows[end], first)) {
        end++;
      }
      final group = rows.sublist(i, end);
      i = end;
      _guard(first.line, () => _ownTransaction(group));
    }
    return _plan();
  }

  static bool _sameId(CsvRow a, CsvRow b) =>
      a.cells.first == b.cells.first && b.cells.first.isNotEmpty;

  void _ownTransaction(List<CsvRow> group) {
    final cells = group.first.cells;
    if (group.any((r) => r.cells.length != exportHeader.length)) {
      throw const _RowProblem(CsvProblem.incompleteRow);
    }
    final kind =
        TransactionKind.values.asNameMap()[cells[2]] ??
        (throw const _RowProblem(CsvProblem.incompleteRow));
    final account = _account(restoreCell(cells[5]), _currency(cells[4]));
    int amount(String text, Currency currency) =>
        switch (parseAmount(text, currency)) {
          AmountValue(:final minor) => minor,
          AmountInvalid() => throw const _RowProblem(CsvProblem.badAmount),
        };
    final minors = [
      for (final r in group) amount(r.cells[3], account.currency),
    ];
    final categorized =
        kind == TransactionKind.expense || kind == TransactionKind.income;
    final to = kind == TransactionKind.transfer
        ? _account(restoreCell(cells[6]), _currency(cells[8]))
        : null;
    final t = Transaction(
      id: restoreCell(cells[0]).isEmpty ? _id() : restoreCell(cells[0]),
      kind: kind,
      date:
          CalendarDate.tryParse(cells[1]) ??
          (throw const _RowProblem(CsvProblem.badDate)),
      accountId: account.id,
      minor: checkedSum(minors),
      toAccountId: to?.id,
      toMinor: to == null ? null : amount(cells[7], to.currency),
      splits: [
        if (categorized)
          for (final (i, r) in group.indexed)
            (
              categoryId: _category(
                restoreCell(r.cells[9]),
                kind == TransactionKind.income
                    ? CategoryKind.income
                    : CategoryKind.expense,
              ),
              minor: minors[i],
            ),
      ],
      payee: restoreCell(cells[10]),
      note: restoreCell(cells[11]),
      tags: _tags(restoreCell(cells[12])),
      createdAt: context.now - _nextId++,
    );
    _validate(t);
    if (t.id.length > 64) throw const _RowProblem(CsvProblem.textTooLong);
    _add(t);
  }
}
