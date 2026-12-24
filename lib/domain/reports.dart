import 'calendar_date.dart';
import 'currency.dart';
import 'entities.dart';
import 'money.dart';

/// One categorized part of a transaction, the input of every report.
final class ReportLine {
  const ReportLine({
    required this.transactionId,
    required this.date,
    required this.kind,
    required this.categoryId,
    required this.amount,
  });

  final String transactionId;
  final CalendarDate date;
  final CategoryKind kind;
  final String categoryId;

  /// Signed effect on the account, like [Transaction.minor].
  final Money amount;
}

/// Finds the rate in force on a day: the latest one dated on or before it.
final class RateTable {
  RateTable(Iterable<ExchangeRate> rates) {
    for (final rate in rates) {
      (_byPair[(rate.from, rate.to)] ??= []).add(rate);
    }
    for (final list in _byPair.values) {
      list.sort((a, b) => b.date.compareTo(a.date));
    }
  }

  final _byPair = <(Currency, Currency), List<ExchangeRate>>{};

  /// Null when no rate is known. Callers must show the original currency.
  Money? convert(Money amount, Currency to, CalendarDate on) {
    if (amount.currency == to) return amount;
    for (final rate in _byPair[(amount.currency, to)] ?? <ExchangeRate>[]) {
      if (rate.date <= on) return rate.rate.convert(amount, to);
    }
    return null;
  }
}

/// Totals in the base currency, or one per currency when a rate is missing.
Map<Currency, int> totalsOf(
  Iterable<Money> amounts,
  RateTable rates,
  Currency base,
  CalendarDate on,
) {
  final original = <Currency, int>{};
  int? converted = 0;
  for (final amount in amounts) {
    original[amount.currency] = checkedAdd(
      original[amount.currency] ?? 0,
      amount.minor,
    );
    final inBase = rates.convert(amount, base, on);
    converted = converted == null || inBase == null
        ? null
        : checkedAdd(converted, inBase.minor);
  }
  return converted == null ? original : {base: converted};
}

/// Report lines grouped so that each group has a single currency. There is one
/// group in the base currency if every line has a rate.
Map<Currency, List<ReportLine>> linesByCurrency(
  Iterable<ReportLine> lines,
  RateTable rates,
  Currency base,
) {
  final original = <Currency, List<ReportLine>>{};
  final converted = <ReportLine>[];
  var complete = true;
  for (final line in lines) {
    (original[line.amount.currency] ??= []).add(line);
    final amount = rates.convert(line.amount, base, line.date);
    if (amount == null) {
      complete = false;
    } else {
      converted.add(
        ReportLine(
          transactionId: line.transactionId,
          date: line.date,
          kind: line.kind,
          categoryId: line.categoryId,
          amount: amount,
        ),
      );
    }
  }
  if (converted.isEmpty && complete) return const {};
  return complete ? {base: converted} : original;
}

final class CategorySlice {
  const CategorySlice({
    required this.categoryIds,
    required this.minor,
    required this.percent,
  });

  /// One category, or several in the "Other" slice.
  final List<String> categoryIds;

  /// Spending as a positive number. Negative when refunds were larger.
  final int minor;

  /// Whole percent of all positive slices. Null for a non-positive slice.
  final int? percent;

  bool get isOther => categoryIds.length > 1;
}

/// Totals by category, largest first. Categories after [maxSlices] - 1 become
/// one "Other" slice. [rollUp] maps a subcategory to its parent.
List<CategorySlice> categoryBreakdown(
  Iterable<ReportLine> lines, {
  required CategoryKind kind,
  String Function(String categoryId)? rollUp,
  int maxSlices = 7,
}) {
  final sign = kind == CategoryKind.expense ? -1 : 1;
  final totals = <String, int>{};
  for (final line in lines) {
    if (line.kind != kind) continue;
    final id = rollUp?.call(line.categoryId) ?? line.categoryId;
    totals[id] = checkedAdd(totals[id] ?? 0, sign * line.amount.minor);
  }
  final sorted = totals.entries.toList()
    ..sort((a, b) {
      final byAmount = b.value.compareTo(a.value);
      return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
    });
  final positive = sorted.where((e) => e.value > 0).toList();
  final shown = positive.length > maxSlices
      ? [
          for (final e in positive.take(maxSlices - 1)) ([e.key], e.value),
          (
            [for (final e in positive.skip(maxSlices - 1)) e.key],
            checkedSum(positive.skip(maxSlices - 1).map((e) => e.value)),
          ),
        ]
      : [
          for (final e in positive) ([e.key], e.value),
        ];
  final percents = wholePercents([for (final (_, minor) in shown) minor]);
  return [
    for (final (i, (ids, minor)) in shown.indexed)
      CategorySlice(categoryIds: ids, minor: minor, percent: percents[i]),
    for (final e in sorted)
      if (e.value <= 0)
        CategorySlice(categoryIds: [e.key], minor: e.value, percent: null),
  ];
}

/// Whole percentages that always add up to 100 (largest remainder method).
List<int> wholePercents(List<int> values) {
  final total = values.fold(BigInt.zero, (sum, v) => sum + BigInt.from(v));
  if (total == BigInt.zero) return [for (final _ in values) 0];
  final hundred = BigInt.from(100);
  final scaled = [for (final v in values) BigInt.from(v) * hundred];
  final result = [for (final s in scaled) (s ~/ total).toInt()];
  final order = [for (var i = 0; i < values.length; i++) i]
    ..sort((a, b) {
      final byRest = (scaled[b] % total).compareTo(scaled[a] % total);
      return byRest != 0 ? byRest : a - b;
    });
  final missing = 100 - checkedSum(result);
  for (final i in order.take(missing)) {
    result[i]++;
  }
  return result;
}

typedef PeriodFlow = ({DateRange period, int income, int spending});

/// Income and spending for each of [periods], both as positive numbers.
List<PeriodFlow> flowByPeriod(
  Iterable<ReportLine> lines,
  List<DateRange> periods,
) {
  final income = List.filled(periods.length, 0);
  final spending = List.filled(periods.length, 0);
  for (final line in lines) {
    final i = periods.indexWhere((p) => p.contains(line.date));
    if (i < 0) continue;
    if (line.kind == CategoryKind.income) {
      income[i] = checkedAdd(income[i], line.amount.minor);
    } else {
      spending[i] = checkedAdd(spending[i], -line.amount.minor);
    }
  }
  return [
    for (final (i, period) in periods.indexed)
      (period: period, income: income[i], spending: spending[i]),
  ];
}

typedef BalancePoint = ({CalendarDate date, int minor});

/// Balance at the end of each of [dates], which must be in ascending order.
/// [changes] must also be in ascending order.
List<BalancePoint> balanceSeries(
  int opening,
  List<BalanceChange> changes,
  List<CalendarDate> dates,
) {
  var balance = opening;
  var next = 0;
  return [
    for (final date in dates)
      (
        date: date,
        minor: () {
          while (next < changes.length && changes[next].date <= date) {
            balance = checkedAdd(balance, changes[next++].minor);
          }
          return balance;
        }(),
      ),
  ];
}

typedef BalanceChange = ({CalendarDate date, int minor});

/// Total balance at the end of each of [dates], over several accounts. There
/// is one series in [base], or one per currency when any rate is missing.
Map<Currency, List<BalancePoint>> balanceHistory(
  List<({Money opening, List<BalanceChange> changes})> accounts, {
  required List<CalendarDate> dates,
  required RateTable rates,
  required Currency base,
}) {
  final original = <Currency, List<int>>{};
  for (final account in accounts) {
    final series = balanceSeries(account.opening.minor, account.changes, dates);
    final sums = original[account.opening.currency] ??= List.filled(
      dates.length,
      0,
    );
    for (final (i, point) in series.indexed) {
      sums[i] = checkedAdd(sums[i], point.minor);
    }
  }
  List<BalancePoint> points(List<int> values) => [
    for (final (i, date) in dates.indexed) (date: date, minor: values[i]),
  ];
  final converted = List.filled(dates.length, 0);
  for (final MapEntry(key: currency, value: values) in original.entries) {
    for (final (i, date) in dates.indexed) {
      final amount = rates.convert(Money(values[i], currency), base, date);
      if (amount == null) {
        return {for (final e in original.entries) e.key: points(e.value)};
      }
      converted[i] = checkedAdd(converted[i], amount.minor);
    }
  }
  return {base: points(converted)};
}

/// Change against the previous period in whole percent, or null when there is
/// nothing meaningful to compare with.
int? percentChange(int current, int previous) => previous <= 0
    ? null
    : divideHalfEven(
        (BigInt.from(current) - BigInt.from(previous)) * BigInt.from(100),
        BigInt.from(previous),
      ).toInt();
