import 'package:drift/drift.dart';

import '../../domain/calendar_date.dart';
import '../../domain/currency.dart';
import '../../domain/entities.dart';
import '../../domain/failure.dart';
import '../../domain/money.dart';
import '../../domain/reports.dart';
import '../records.dart';
import 'repository.dart';

/// Every field is optional; the ones that are set must all match.
final class TransactionFilter {
  const TransactionFilter({
    this.text = '',
    this.kind,
    this.accountId,
    this.categoryIds = const {},
    this.tag,
    this.range,
    this.minMinor,
    this.maxMinor,
  });

  final String text;
  final TransactionKind? kind;
  final String? accountId;
  final Set<String> categoryIds;
  final String? tag;
  final DateRange? range;

  /// Bounds for the absolute amount.
  final int? minMinor;
  final int? maxMinor;

  bool get isEmpty =>
      text.trim().isEmpty &&
      kind == null &&
      accountId == null &&
      categoryIds.isEmpty &&
      tag == null &&
      range == null &&
      minMinor == null &&
      maxMinor == null;

  @override
  bool operator ==(Object other) =>
      other is TransactionFilter &&
      other.text == text &&
      other.kind == kind &&
      other.accountId == accountId &&
      other.categoryIds.length == categoryIds.length &&
      other.categoryIds.containsAll(categoryIds) &&
      other.tag == tag &&
      other.range == range &&
      other.minMinor == minMinor &&
      other.maxMinor == maxMinor;

  @override
  int get hashCode => Object.hash(
    text,
    kind,
    accountId,
    Object.hashAllUnordered(categoryIds),
    tag,
    range,
    minMinor,
    maxMinor,
  );
}

final class TransactionsRepository extends Repository {
  TransactionsRepository(
    super.store, {
    required super.clock,
    required super.newId,
  });

  /// Newest first, at most [limit].
  Stream<List<Transaction>> watchList(
    TransactionFilter filter, {
    required int limit,
  }) => watch([
    db.transactions,
    db.transactionSplits,
    db.transactionTags,
  ], () => list(filter, limit: limit));

  Future<List<Transaction>> list(
    TransactionFilter filter, {
    int limit = -1,
  }) async {
    final (where, variables) = _where(filter);
    final rows = await db
        .customSelect(
          'SELECT t.* FROM transactions t WHERE $where '
          'ORDER BY t.date DESC, t.created_at DESC, t.id LIMIT ?',
          variables: [...variables, Variable(limit)],
        )
        .get();
    return store.assemble([for (final r in rows) db.transactions.map(r.data)]);
  }

  (String, List<Variable>) _where(TransactionFilter f) {
    final parts = ['t.deleted = 0'];
    final variables = <Variable>[];
    void add(String sql, List<Object> values) {
      parts.add(sql);
      variables.addAll([for (final v in values) Variable(v)]);
    }

    final text = f.text.trim().toLowerCase();
    if (text.isNotEmpty) {
      final escaped = text.replaceAllMapped(
        RegExp(r'[\\%_]'),
        (m) => '\\${m[0]}',
      );
      add(r"t.search_text LIKE ? ESCAPE '\'", ['%$escaped%']);
    }
    if (f.kind case final kind?) add('t.kind = ?', [kind.name]);
    if (f.accountId case final id?) {
      add('(t.account_id = ? OR t.to_account_id = ?)', [id, id]);
    }
    if (f.range case (:final start, :final end)) {
      add('t.date BETWEEN ? AND ?', ['$start', '$end']);
    }
    if (f.minMinor case final min?) add('abs(t.minor) >= ?', [min]);
    if (f.maxMinor case final max?) add('abs(t.minor) <= ?', [max]);
    if (f.categoryIds.isNotEmpty) {
      final marks = List.filled(f.categoryIds.length, '?').join(', ');
      add(
        'EXISTS (SELECT 1 FROM transaction_splits s '
        'WHERE s.transaction_id = t.id AND s.category_id IN ($marks))',
        [...f.categoryIds],
      );
    }
    if (f.tag case final tag?) {
      add(
        'EXISTS (SELECT 1 FROM transaction_tags g '
        'WHERE g.transaction_id = t.id AND g.tag = ?)',
        [tag],
      );
    }
    return (parts.join(' AND '), variables);
  }

  Future<Transaction?> find(String id) async =>
      switch (await store.get(RecordType.transaction, id)) {
        (value: final Transaction t, deleted: false) => t,
        _ => null,
      };

  /// Creates or replaces a transaction. Saving the same ID twice, as a double
  /// tap does, stores one transaction.
  Future<Result<Transaction>> save(Transaction t) =>
      write(() async => (await saveAll([t])).single);

  /// Saves inside a transaction that the caller already opened.
  Future<List<Transaction>> saveAll(
    List<Transaction> all, {
    bool generated = false,
  }) async {
    final accounts = {
      for (final r in await db.select(db.accounts).get())
        r.id: accountFromRow(r),
    };
    for (final t in all) {
      if (validateTransaction(t) case final problem?) {
        throw Abort(InvalidTransaction(problem));
      }
      final from = accounts[t.accountId];
      final to = accounts[t.toAccountId];
      if (from == null || (t.toAccountId != null && to == null)) {
        throw const Abort(NotFound());
      }
      // Within one currency money cannot appear or vanish on the way.
      if (to != null && to.currency == from.currency && t.toMinor != -t.minor) {
        throw const Abort(
          InvalidTransaction(TransactionProblem.wrongTransferSign),
        );
      }
      await store.put(t, generated: generated);
    }
    await checkTotals({
      for (final t in all) ...[t.accountId, ?t.toAccountId],
    });
    return all;
  }

  /// Refuses a save after which a balance could not be shown exactly on every
  /// platform.
  Future<void> checkTotals(Set<String> accountIds) async {
    for (final id in accountIds) {
      final row = await db
          .customSelect(
            'SELECT '
            '(SELECT COALESCE(SUM(minor), 0) FROM transactions '
            ' WHERE account_id = ?1 AND deleted = 0) AS own, '
            '(SELECT COALESCE(SUM(to_minor), 0) FROM transactions '
            ' WHERE to_account_id = ?1 AND to_account_id IS NOT NULL '
            ' AND deleted = 0) AS received',
            variables: [Variable(id)],
          )
          .getSingle();
      final total = checkedAdd(row.read<int>('own'), row.read<int>('received'));
      checkedAdd(total, maxAmountMinor * total.sign);
    }
  }

  Future<Result<void>> delete(String id) => _setDeleted(id, deleted: true);

  Future<Result<void>> restore(String id) => _setDeleted(id, deleted: false);

  Future<Result<void>> _setDeleted(String id, {required bool deleted}) =>
      write(() async {
        final record =
            await store.get(RecordType.transaction, id) ??
            (throw const Abort(NotFound()));
        await store.put(record.value, deleted: deleted);
      });

  /// The account of the entry that was added last.
  Future<String?> latestAccount() async {
    final row = await db
        .customSelect(
          'SELECT account_id FROM transactions WHERE deleted = 0 '
          'ORDER BY date DESC, created_at DESC, id LIMIT 1',
        )
        .getSingleOrNull();
    return row?.read<String>('account_id');
  }

  Future<List<String>> payees(String prefix) async {
    final escaped = prefix.toLowerCase().replaceAllMapped(
      RegExp(r'[\\%_]'),
      (m) => '\\${m[0]}',
    );
    final rows = await db
        .customSelect(
          'SELECT payee FROM transactions '
          "WHERE deleted = 0 AND payee <> '' "
          r"AND search_text LIKE ? ESCAPE '\' "
          'GROUP BY payee ORDER BY COUNT(*) DESC, payee LIMIT 5',
          variables: [Variable('$escaped%')],
        )
        .get();
    return [for (final r in rows) r.read<String>('payee')];
  }

  Stream<List<String>> watchTags() => watch([db.transactionTags], () async {
    final rows = await db
        .customSelect(
          'SELECT DISTINCT g.tag FROM transaction_tags g '
          'JOIN transactions t ON t.id = g.transaction_id '
          'WHERE t.deleted = 0 ORDER BY g.tag',
        )
        .get();
    return [for (final r in rows) r.read<String>('tag')];
  });

  Stream<List<ReportLine>> watchReportLines(
    DateRange range, {
    String? accountId,
  }) => watch([
    db.transactions,
    db.transactionSplits,
  ], () => reportLines(range, accountId: accountId));

  /// Categorized parts of income and expenses, the input of all reports.
  Future<List<ReportLine>> reportLines(
    DateRange range, {
    String? accountId,
  }) async {
    final rows = await db
        .customSelect(
          'SELECT t.id, t.date, t.kind, s.category_id, s.minor, a.currency '
          'FROM transactions t '
          'JOIN transaction_splits s ON s.transaction_id = t.id '
          'JOIN accounts a ON a.id = t.account_id '
          'WHERE t.deleted = 0 AND t.date BETWEEN ? AND ?'
          '${accountId == null ? '' : ' AND t.account_id = ?'}',
          variables: [
            Variable('${range.start}'),
            Variable('${range.end}'),
            if (accountId != null) Variable(accountId),
          ],
        )
        .get();
    // Few distinct dates and currencies repeat over many rows.
    final dates = <String, CalendarDate>{};
    return [
      for (final r in rows)
        ReportLine(
          transactionId: r.read<String>('id'),
          date: dates[r.read<String>('date')] ??= CalendarDate.parse(
            r.read<String>('date'),
          ),
          kind: r.read<String>('kind') == TransactionKind.income.name
              ? CategoryKind.income
              : CategoryKind.expense,
          categoryId: r.read<String>('category_id'),
          amount: Money(
            r.read<int>('minor'),
            Currency.of(r.read<String>('currency')),
          ),
        ),
    ];
  }
}
