import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/data/csv/csv_codec.dart';
import 'package:pennyleaf/data/csv/csv_import.dart';
import 'package:pennyleaf/data/records.dart';
import 'package:pennyleaf/data/repositories/files_repository.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/failure.dart';

import '../support/property.dart';
import '../support/world.dart';

Uint8List bytes(String text) => utf8.encode(text);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  group('parser', () {
    test('handles quotes, line breaks, blank lines and line numbers', () {
      final rows = parseCsv('a,b\r\n"1\n2","say ""hi"""\r\n\r\nx,\ry,"', ',');
      expect(rows.map((r) => r.cells), [
        ['a', 'b'],
        ['1\n2', 'say "hi"'],
        ['x', ''],
        ['y', ''],
      ]);
      expect(rows.map((r) => r.line), [1, 2, 5, 6]);
    });
    test('detects the delimiter outside quotes', () {
      expect(detectDelimiter('"a,b,c";d;e\n1,2,3,4,5'), ';');
      expect(detectDelimiter('a\tb'), '\t');
      expect(detectDelimiter('a'), ',');
    });
    test('detects and decodes encodings', () {
      String read(List<int> raw, [String language = 'uk']) {
        final data = Uint8List.fromList(raw);
        return decodeText(data, detectEncoding(data, language));
      }

      expect(read([0xEF, 0xBB, 0xBF, ...bytes('Їжа')]), 'Їжа');
      expect(read([0xFF, 0xFE, 0x07, 0x04]), 'Ї');
      expect(read([0xFE, 0xFF, 0x04, 0x07]), 'Ї');
      expect(read([0xAF, 0xE6, 0xE0]), 'Їжа');
      expect(read([0x43, 0x61, 0x66, 0xE9], 'en'), 'Café');
    });
    forAll('reads back everything it writes', (r) {
      const alphabet = ['a', '"', ',', ';', '\n', '\r\n', 'Ї', ' ', "'", '='];
      final rows = List.generate(
        1 + r.nextInt(6),
        (_) => List.generate(
          2,
          (_) => List.generate(
            r.nextInt(8),
            (_) => alphabet[r.nextInt(alphabet.length)],
          ).join(),
        ),
      );
      final read = parseCsv(encodeCsv(rows), ',');
      expect(read.map((row) => row.cells).toList(), rows);
    });
    forAll('neutralizing is reversible and defuses formulas', (r) {
      const starts = ['=', '+', '-', '@', "'", "'=", '\t', 'x', ''];
      final text = '${starts[r.nextInt(starts.length)]}SUM(${r.nextInt(9)})';
      final safe = neutralizeCell(text);
      expect(restoreCell(safe), text);
      expect(safe, isNot(matches(RegExp('^[=+@\t-]'))));
    });
  });

  group('dates', () {
    test('an ambiguous file keeps both orders', () {
      expect(possibleDateOrders(['03/04/2026', '05/06/2026']), {
        DateOrder.dayMonthYear,
        DateOrder.monthDayYear,
      });
      expect(possibleDateOrders(['03/04/2026', '25/06/2026']), {
        DateOrder.dayMonthYear,
      });
      expect(possibleDateOrders(['2026-03-04']), {DateOrder.yearMonthDay});
      expect(possibleDateOrders([]), isEmpty);
    });
    test('accepts times and two-digit years, rejects impossible days', () {
      expect(
        parseDate('04.03.26 10:15', DateOrder.dayMonthYear),
        d('2026-03-04'),
      );
      expect(
        parseDate('2026-03-04T10:15:00Z', DateOrder.yearMonthDay),
        d('2026-03-04'),
      );
      expect(parseDate('31.02.2026', DateOrder.dayMonthYear), isNull);
      expect(parseDate('yesterday', DateOrder.dayMonthYear), isNull);
    });
  });

  group('import', () {
    late World w;
    setUp(() async {
      w = World();
      await w.seed();
    });
    tearDown(() => w.close());

    Future<CsvInspection> inspect(String text) async =>
        ok(await w.files.inspect(bytes(text), languageCode: 'en'));

    Future<CsvPlan> plan(String text, [CsvMapping? mapping]) async {
      final file = await inspect(text);
      return ok(
        await w.files.plan(
          file,
          mapping ?? file.suggestion,
          targetAccountId: 'a',
        ),
      );
    }

    test('suggests a mapping and reports bad rows by line', () async {
      final file = await inspect(
        'Дата;Сума;Опис;Категорія\n'
        '01.03.2026;-1 234,50;"Shop\nСклад";Food\n'
        '02.03.2026;abc;x;Food\n'
        '32.03.2026;5;x;Food\n'
        '03.03.2026;0;x;Food\n'
        '04.03.2026;100,00;Client;New income\n',
      );
      expect(file.isOwnExport, isFalse);
      expect(file.suggestion.decimalComma, isTrue);
      final result = ok(
        await w.files.plan(
          file,
          file.suggestion.copyWith(dateOrder: DateOrder.dayMonthYear),
          targetAccountId: 'a',
        ),
      );
      expect(result.transactions.map((t) => t.minor), [-123450, 10000]);
      expect(result.transactions.first.splits.single.categoryId, 'food');
      expect(result.newCategories.single.name, 'New income');
      expect(result.newCategories.single.kind, CategoryKind.income);
      expect(result.problems, [
        (line: 4, problem: CsvProblem.badAmount),
        (line: 5, problem: CsvProblem.badDate),
        (line: 6, problem: CsvProblem.zeroAmount),
      ]);
    });

    test('finds duplicates but keeps real repetitions', () async {
      ok(
        await w.transactions.save(
          expense('t', -500, date: '2026-03-01', payee: 'Coffee'),
        ),
      );
      const text =
          'date,amount,payee\n'
          '2026-03-01,-5,coffee\n'
          '2026-03-01,-5,Coffee\n';
      final result = await plan(text);
      expect(result.duplicates, hasLength(1));
      expect(result.transactions, hasLength(1));
      expect(ok(await w.files.commit(result, includeDuplicates: true)), 2);
      expect(await w.balance('a'), -1500);
    });

    test('checks currencies and creates unknown accounts', () async {
      final result = await plan(
        'date,amount,account,currency\n'
        '2026-03-01,-5,Account a,USD\n'
        '2026-03-01,-5,Travel card,EUR\n'
        '2026-03-01,-5,Account a,ZZZ\n'
        '2026-03-01,-6,${'x' * 81},EUR\n',
      );
      expect(result.problems.map((p) => p.problem), [
        CsvProblem.currencyMismatch,
        CsvProblem.badCurrency,
        CsvProblem.textTooLong,
      ]);
      expect(result.newAccounts.single.currency.code, 'EUR');
      ok(await w.files.commit(result, includeDuplicates: false));
      expect(await w.balance(result.newAccounts.single.id), -500);
    });

    test('amounts can be listed as positive spending', () async {
      final file = await inspect('date,amount\n2026-03-01,5\n');
      final result = ok(
        await w.files.plan(
          file,
          file.suggestion.copyWith(positiveIsSpending: true),
          targetAccountId: 'a',
        ),
      );
      expect(result.transactions.single.minor, -500);
    });

    test('an empty file is refused', () async {
      failed<FileUnreadable>(
        await w.files.inspect(Uint8List(0), languageCode: 'en'),
      );
    });

    test('cancelling halfway saves nothing', () async {
      final result = await plan(
        'date,amount\n${List.filled(1200, '2026-03-01,-1').join('\n')}',
      );
      final token = CancelToken();
      failed<Cancelled>(
        await w.files.commit(
          result,
          includeDuplicates: false,
          token: token,
          onProgress: (p) => token.cancelled = p > 0.5,
        ),
      );
      expect(await w.transactions.list(const TransactionFilter()), isEmpty);
    });

    test('one broken record rolls the whole import back', () async {
      ok(await w.transactions.save(expense('t', -1)));
      final broken = CsvPlan(
        transactions: [expense('new', -5), expense('t', -5)],
        newAccounts: const [],
        newCategories: const [],
        duplicates: const [],
        problems: const [],
      );
      failed<UnexpectedFailure>(
        await w.files.commit(broken, includeDuplicates: false),
      );
      expect(await w.balance('a'), -1);
    });

    test('imports 50,000 rows', () async {
      final text = StringBuffer('date,amount,payee\n');
      for (var i = 0; i < 50000; i++) {
        text.writeln('2026-0${1 + i % 9}-1${i % 9},-${1 + i % 90}.50,Shop $i');
      }
      final result = await plan('$text');
      expect(result.transactions, hasLength(50000));
      expect(ok(await w.files.commit(result, includeDuplicates: false)), 50000);
      final row = await w.db
          .customSelect('SELECT COUNT(*) AS n FROM transactions')
          .getSingle();
      expect(row.read<int>('n'), 50000);
    });
  });

  test('the own export restores every transaction in a new app', () async {
    final a = World();
    await a.seed();
    final originals = [
      expense(
        '1',
        -300,
        splits: [
          (categoryId: 'food', minor: -100),
          (categoryId: 'home', minor: -200),
        ],
        payee: '=SUM(A1)',
        note: "'quoted\nline",
        tags: ['+x', 'y'],
      ),
      expense('2', 250, payee: '-refund'),
      expense('3', 9900, kind: TransactionKind.income, category: 'salary'),
      transfer('4', 'a', 'u', 4100, received: 100),
      expense('5', -100, category: 'cafes', payee: '@home'),
    ];
    for (final t in originals) {
      ok(await a.transactions.save(t));
    }
    ok(await a.accounts.adjustBalance('b', 777));
    final file = ok(await a.files.exportAllCsv());
    final text = utf8.decode(file);
    expect(text, contains(",'=SUM(A1),"));

    final b = World();
    ok(await b.settings.setUp(uah, 'en'));
    final inspection = ok(await b.files.inspect(file, languageCode: 'en'));
    expect(inspection.isOwnExport, isTrue);
    Future<CsvPlan> plan() async => ok(
      await b.files.plan(
        inspection,
        inspection.suggestion,
        targetAccountId: 'none',
      ),
    );
    ok(await b.files.commit(await plan(), includeDuplicates: false));
    for (final original in originals) {
      final copy = (await b.transactions.find(original.id))!;
      Json comparable(Transaction t) => recordToJson(t)
        ..remove('accountId')
        ..remove('toAccountId')
        ..remove('createdAt');
      expect(comparable(copy), comparable(original));
    }
    expect((await b.accounts.all()).map((x) => x.balance.minor).toSet(), {
      -300 + 250 + 9900 - 4100 - 100,
      777,
      100,
    });
    final again = await plan();
    expect(again.problems, isEmpty);
    expect(again.transactions, isEmpty);
    expect(again.duplicates, hasLength(6));
    await a.close();
    await b.close();
  });
}
