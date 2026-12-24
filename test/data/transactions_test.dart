import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/failure.dart';
import 'package:pennyleaf/domain/money.dart';

import '../support/world.dart';

void main() {
  late World w;
  setUp(() async {
    w = World();
    await w.seed();
  });
  tearDown(() => w.close());

  Future<List<String>> ids(TransactionFilter filter) async => [
    for (final t in await w.transactions.list(filter)) t.id,
  ];

  test('stores and reads back every field', () async {
    final t = expense(
      't',
      -300,
      splits: [
        (categoryId: 'food', minor: -100),
        (categoryId: 'home', minor: -200),
      ],
      payee: 'Shop',
      note: 'line 1\nline 2',
      tags: ['b', 'a'],
    );
    ok(await w.transactions.save(t));
    final read = (await w.transactions.find('t'))!;
    expect(read.splits, t.splits);
    expect((read.payee, read.note), ('Shop', 'line 1\nline 2'));
    expect(read.tags, ['a', 'b']);
    expect(read.date, t.date);
  });

  test('saving the same ID twice stores one transaction', () async {
    await Future.wait([
      w.transactions.save(expense('t', -100)),
      w.transactions.save(expense('t', -100)),
    ]);
    expect(await ids(const TransactionFilter()), ['t']);
    expect(await w.balance('a'), -100);
  });

  test('refuses invalid data and changes nothing', () async {
    ok(await w.transactions.save(expense('t', -100)));
    final mismatch = failed<InvalidTransaction>(
      await w.transactions.save(
        expense('t', -200, splits: [(categoryId: 'food', minor: -100)]),
      ),
    );
    expect(mismatch.problem, TransactionProblem.splitMismatch);
    failed<InvalidTransaction>(
      await w.transactions.save(transfer('x', 'a', 'a', 5)),
    );
    failed<InvalidTransaction>(
      await w.transactions.save(transfer('x', 'a', 'b', 5, received: 6)),
    );
    failed<NotFound>(
      await w.transactions.save(expense('x', -5, accountId: 'nope')),
    );
    failed<UnexpectedFailure>(
      await w.transactions.save(expense('x', -5, category: 'nope')),
    );
    expect(await w.balance('a'), -100);
    expect(await ids(const TransactionFilter()), ['t']);
  });

  test('delete removes both sides of a transfer and undo restores', () async {
    ok(await w.transactions.save(transfer('t', 'a', 'b', 100)));
    ok(await w.transactions.delete('t'));
    expect([await w.balance('a'), await w.balance('b')], [0, 0]);
    expect(await w.transactions.find('t'), isNull);
    ok(await w.transactions.restore('t'));
    expect([await w.balance('a'), await w.balance('b')], [-100, 100]);
    failed<NotFound>(await w.transactions.delete('nope'));
  });

  test('no storage left gives a clear failure and no partial entry', () async {
    final pages = await w.db.customSelect('PRAGMA page_count').getSingle();
    await w.db.customStatement(
      'PRAGMA max_page_count = ${pages.read<int>('page_count')}',
    );
    late Result<Transaction> result;
    var saved = 0;
    do {
      result = await w.transactions.save(
        expense('t$saved', -1, note: 'x' * 1000, tags: ['a$saved', 'b']),
      );
      if (result is Ok) saved++;
    } while (result is Ok && saved < 200);
    failed<StorageFull>(result);
    expect(await ids(const TransactionFilter()), hasLength(saved));
    expect(await w.balance('a'), -saved);
  });

  test('a date is stored as written, without time or zone', () async {
    ok(await w.transactions.save(expense('t', -1, date: '2026-03-29')));
    final row = await w.db
        .customSelect('SELECT date FROM transactions')
        .getSingle();
    expect(row.read<String>('date'), '2026-03-29');
  });

  test('refuses a total that is not exact on web', () async {
    ok(await w.transactions.save(expense('t', -maxAmountMinor)));
    await w.db.customStatement(
      'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n '
      'WHERE i < 9005) '
      'INSERT INTO transactions (id, kind, date, account_id, minor, payee, '
      "note, created_at, search_text) SELECT 'x' || i, 'adjustment', "
      "'2026-01-01', 'a', -$maxAmountMinor, '', '', 0, '' FROM n",
    );
    failed<TotalTooLarge>(
      await w.transactions.save(expense('last', -maxAmountMinor)),
    );
    expect(await w.transactions.find('last'), isNull);
  });

  test('filters combine', () async {
    for (final t in [
      expense('1', -100, payee: 'Кав’ЯРНЯ', date: '2026-03-01'),
      expense('2', -5000, category: 'home', tags: ['x_y'], date: '2026-03-02'),
      expense(
        '3',
        700,
        category: 'salary',
        kind: TransactionKind.income,
        note: '100% bonus',
        date: '2026-03-03',
      ),
      transfer('4', 'a', 'b', 900, date: '2026-03-04'),
    ]) {
      ok(await w.transactions.save(t));
    }
    expect(await ids(const TransactionFilter()), ['4', '3', '2', '1']);
    expect(await ids(const TransactionFilter(text: 'кав’ярня')), ['1']);
    expect(await ids(const TransactionFilter(text: '100%')), ['3']);
    expect(await ids(const TransactionFilter(text: '%')), ['3']);
    expect(await ids(const TransactionFilter(text: 'x_')), ['2']);
    expect(await ids(const TransactionFilter(tag: 'x_y')), ['2']);
    expect(await ids(const TransactionFilter(accountId: 'b')), ['4']);
    expect(await ids(const TransactionFilter(minMinor: 700, maxMinor: 1000)), [
      '4',
      '3',
    ]);
    expect(await ids(const TransactionFilter(categoryIds: {'food', 'home'})), [
      '2',
      '1',
    ]);
    expect(
      await ids(
        TransactionFilter(
          kind: TransactionKind.expense,
          range: (start: d('2026-03-02'), end: d('2026-03-31')),
        ),
      ),
      ['2'],
    );
    expect(const TransactionFilter(text: ' ').isEmpty, isTrue);
    expect(
      const TransactionFilter(categoryIds: {'a', 'b'}),
      const TransactionFilter(categoryIds: {'b', 'a'}),
    );
    expect(await w.transactions.watchTags().first, ['x_y']);
    expect(await w.transactions.payees('кав'), ['Кав’ЯРНЯ']);
  });

  test('suggests payees whose names contain wildcards', () async {
    for (final (i, payee) in ['100% Juice', '1000 Things', 'a_b'].indexed) {
      ok(await w.transactions.save(expense('$i', -100, payee: payee)));
    }
    expect(await w.transactions.payees('100%'), ['100% Juice']);
    expect(await w.transactions.payees('a_'), ['a_b']);
    expect(await w.transactions.payees('_'), isEmpty);
  });

  test('report lines cover splits and skip transfers', () async {
    ok(await w.transactions.save(transfer('1', 'a', 'b', 900)));
    ok(
      await w.transactions.save(
        expense(
          '2',
          -300,
          splits: [
            (categoryId: 'food', minor: -100),
            (categoryId: 'home', minor: -200),
          ],
        ),
      ),
    );
    final lines = await w.transactions.reportLines((
      start: d('2026-03-01'),
      end: d('2026-03-31'),
    ));
    expect(checkedSum(lines.map((l) => l.amount.minor)), -300);
    expect(lines, hasLength(2));
  });

  test('every list and balance query uses an index', () async {
    Future<String> plan(String sql) async {
      final rows = await w.db.customSelect('EXPLAIN QUERY PLAN $sql').get();
      return rows.map((r) => r.read<String>('detail')).join('\n');
    }

    for (final sql in [
      'SELECT * FROM transactions t WHERE t.deleted = 0 '
          'ORDER BY t.date DESC, t.created_at DESC, t.id LIMIT 50',
      'SELECT SUM(minor) FROM transactions '
          "WHERE account_id = 'a' AND deleted = 0",
      'SELECT SUM(to_minor) FROM transactions WHERE to_account_id = '
          "'a' AND to_account_id IS NOT NULL AND deleted = 0",
      "SELECT id FROM transactions WHERE rule_id = 'r'",
      'SELECT COUNT(*) FROM transaction_splits s JOIN transactions t '
          "ON t.id = s.transaction_id WHERE s.category_id = 'food'",
      'SELECT * FROM transactions t JOIN transaction_splits s '
          'ON s.transaction_id = t.id WHERE t.deleted = 0 '
          "AND t.date BETWEEN '2026-01-01' AND '2026-02-01'",
    ]) {
      final steps = await plan(sql);
      expect(
        steps.split('\n').where((s) => s.startsWith('SCAN')),
        everyElement(contains('USING')),
        reason: '$sql\n$steps',
      );
      expect(steps, isNot(contains('TEMP B-TREE')), reason: sql);
    }
  });
}
