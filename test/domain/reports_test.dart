import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/domain/budget.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/domain/reports.dart';

import '../support/property.dart';

CalendarDate d(String text) => CalendarDate.parse(text);
final uah = Currency.of('UAH');
final usd = Currency.of('USD');

ReportLine line(
  String category,
  int minor, {
  String date = '2026-01-10',
  CategoryKind kind = CategoryKind.expense,
  Currency? currency,
}) => ReportLine(
  transactionId: 't$category$minor$date',
  date: d(date),
  kind: kind,
  categoryId: category,
  amount: Money(minor, currency ?? uah),
);

void main() {
  final rates = RateTable([
    ExchangeRate(from: usd, to: uah, date: d('2026-01-05'), rate: Rate(40, 0)),
    ExchangeRate(from: usd, to: uah, date: d('2026-02-01'), rate: Rate(42, 0)),
  ]);

  group('currencies', () {
    test('uses the latest rate on or before the day', () {
      Money? at(String date) => rates.convert(Money(100, usd), uah, d(date));
      expect(at('2026-01-04'), isNull);
      expect(at('2026-01-31'), Money(4000, uah));
      expect(at('2026-02-01'), Money(4200, uah));
      expect(rates.convert(Money(1, uah), usd, d('2026-02-01')), isNull);
    });
    test('shows totals per currency when a rate is missing', () {
      final amounts = [Money(100, usd), Money(50, uah), Money(1, usd)];
      expect(totalsOf(amounts, rates, uah, d('2026-01-10')), {uah: 4090});
      expect(totalsOf(amounts, rates, uah, d('2026-01-01')), {
        usd: 101,
        uah: 50,
      });
      expect(totalsOf([], rates, uah, d('2026-01-01')), {uah: 0});
    });
    test('converts report lines only if every rate is known', () {
      final known = [line('a', -100, currency: usd), line('b', -5)];
      final converted = linesByCurrency(known, rates, uah);
      expect(converted.keys, [uah]);
      expect(converted[uah]!.map((l) => l.amount.minor), [-4000, -5]);
      final mixed = linesByCurrency(
        [...known, line('a', -7, currency: usd, date: '2026-01-01')],
        rates,
        uah,
      );
      expect(mixed[usd]!.map((l) => l.amount.minor), [-100, -7]);
      expect(mixed[uah], hasLength(1));
      expect(linesByCurrency([], rates, uah), isEmpty);
    });
  });

  group('categoryBreakdown', () {
    List<CategorySlice> expenses(List<ReportLine> lines) =>
        categoryBreakdown(lines, kind: CategoryKind.expense);

    test('handles an empty period and a single category', () {
      expect(expenses([]), isEmpty);
      final only = expenses([
        line('a', -5),
        line('i', 9, kind: CategoryKind.income),
      ]);
      expect(only.single.percent, 100);
      expect(only.single.minor, 5);
    });
    test('groups many small categories as Other', () {
      final slices = expenses([
        for (var i = 0; i < 20; i++)
          line('c${'$i'.padLeft(2, '0')}', -(100 - i)),
      ]);
      expect(slices, hasLength(7));
      expect(slices.last.isOther, isTrue);
      expect(slices.last.categoryIds, hasLength(14));
      expect(checkedSum(slices.map((s) => s.percent!)), 100);
    });
    test('keeps categories with net refunds, without a percentage', () {
      final slices = expenses([line('a', -10), line('b', 30), line('c', -10)]);
      expect(slices.map((s) => s.categoryIds.single), ['a', 'c', 'b']);
      expect(slices.map((s) => s.percent), [50, 50, null]);
      expect(slices.last.minor, -30);
    });
    test('rolls subcategories up to their parent', () {
      final slices = categoryBreakdown(
        [line('cafe', -10), line('food', -5)],
        kind: CategoryKind.expense,
        rollUp: (id) => id == 'cafe' ? 'food' : id,
      );
      expect(slices.single.minor, 15);
    });
    forAll('slices add up to the lines and percentages to 100', (r) {
      final lines = List.generate(
        1 + r.nextInt(60),
        (i) =>
            line('${r.nextInt(15)}', randomBetween(r, -maxAmountMinor, 5000)),
      );
      final slices = expenses(lines);
      expect(
        checkedSum(slices.map((s) => s.minor)),
        -checkedSum(lines.map((l) => l.amount.minor)),
      );
      final percents = slices.map((s) => s.percent).nonNulls;
      if (percents.isNotEmpty) expect(checkedSum(percents), 100);
    });
  });

  test('percentages of nothing are zero', () {
    expect(wholePercents([0, 0]), [0, 0]);
    expect(wholePercents([1, 1, 1]), [34, 33, 33]);
  });

  test('flow separates income and spending per period', () {
    final jan = budgetPeriod(d('2026-01-01'), 1);
    final flow = flowByPeriod(
      [
        line('a', -100),
        line('a', 30, date: '2026-01-31'),
        line('s', 500, kind: CategoryKind.income, date: '2026-02-01'),
        line('a', -1, date: '2026-03-01'),
      ],
      [jan, shiftPeriod(jan, 1)],
    );
    expect((flow[0].spending, flow[0].income), (70, 0));
    expect((flow[1].spending, flow[1].income), (0, 500));
  });

  test('balance series ends at opening plus all changes', () {
    final series = balanceSeries(
      1000,
      [
        (date: d('2026-01-02'), minor: -100),
        (date: d('2026-01-02'), minor: -50),
        (date: d('2026-01-04'), minor: 10),
      ],
      [d('2026-01-01'), d('2026-01-02'), d('2026-01-04')],
    );
    expect(series.map((p) => p.minor), [1000, 850, 860]);
    expect(series.last.date, d('2026-01-04'));
  });

  test('balance history adds accounts and falls back to each currency', () {
    final accounts = [
      (
        opening: Money(1000, uah),
        changes: [(date: d('2026-01-06'), minor: -100)],
      ),
      (opening: Money(500, uah), changes: <BalanceChange>[]),
      (opening: Money(10, usd), changes: [(date: d('2026-01-06'), minor: 5)]),
    ];
    Map<Currency, List<int>> history(List<String> dates) => balanceHistory(
      accounts,
      dates: [for (final date in dates) d(date)],
      rates: rates,
      base: uah,
    ).map((c, points) => MapEntry(c, [for (final p in points) p.minor]));

    expect(history(['2026-01-05', '2026-02-01']), {
      uah: [1500 + 400, 1400 + 630],
    });
    expect(history(['2026-01-01', '2026-02-01']), {
      uah: [1500, 1400],
      usd: [10, 15],
    });
  });

  test('change is only given when it means something', () {
    expect(percentChange(150, 100), 50);
    expect(percentChange(0, 100), -100);
    expect(percentChange(5, 0), isNull);
  });
}
