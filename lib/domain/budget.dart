import 'calendar_date.dart';
import 'money.dart';

/// The budget month that contains [date] when months start on [startDay].
DateRange budgetPeriod(CalendarDate date, int startDay) {
  RangeError.checkValueInInterval(startDay, 1, 28, 'startDay');
  final sameMonth = CalendarDate(date.year, date.month, startDay);
  final start = date.day >= startDay ? sameMonth : sameMonth.addMonths(-1);
  return (start: start, end: start.addMonths(1).addDays(-1));
}

DateRange shiftPeriod(DateRange period, int months) {
  final start = period.start.addMonths(months);
  return (start: start, end: start.addMonths(1).addDays(-1));
}

/// A limit that applies from [from] until a later limit replaces it.
typedef BudgetLimit = ({CalendarDate from, int minor});

final class Budget {
  const Budget({
    required this.id,
    required this.currencyCode,
    required this.limits,
    this.categoryId,
    this.rollover = false,
  });

  final String id;

  /// Null is the overall budget.
  final String? categoryId;
  final String currencyCode;
  final bool rollover;

  /// History of limits, so changing this month does not rewrite the past.
  final List<BudgetLimit> limits;

  /// The limit in force during [period], or null before the budget existed.
  int? limitIn(DateRange period) {
    BudgetLimit? current;
    for (final limit in limits) {
      if (limit.from <= period.end &&
          (current == null || limit.from >= current.from)) {
        current = limit;
      }
    }
    return current?.minor;
  }

  /// [limits] after setting [minor] for [period] and the ones that follow.
  List<BudgetLimit> withLimit(DateRange period, int minor) => [
    for (final limit in limits)
      if (limit.from < period.start) limit,
    (from: period.start, minor: minor),
  ];
}

enum BudgetAlert { none, near, over }

final class BudgetStatus {
  const BudgetStatus({
    required this.limit,
    required this.carried,
    required this.spent,
    required this.projected,
  });

  final int limit;

  /// Unused (positive) or overspent (negative) amount from earlier periods.
  final int carried;

  /// Spending minus refunds. Negative when refunds are larger.
  final int spent;

  /// Spending at the end of the period if the current pace continues.
  final int projected;

  int get available => checkedAdd(limit, carried);
  int get remaining => checkedAdd(available, -spent);

  BudgetAlert get alert {
    if (spent <= 0) return BudgetAlert.none;
    if (spent >= available) return BudgetAlert.over;
    return BigInt.from(spent) * BigInt.from(100) >=
            BigInt.from(available) * BigInt.from(80)
        ? BudgetAlert.near
        : BudgetAlert.none;
  }
}

/// [spentIn] returns spending minus refunds for one period.
BudgetStatus? budgetStatus(
  Budget budget, {
  required DateRange period,
  required CalendarDate today,
  required int Function(DateRange period) spentIn,
}) {
  final limit = budget.limitIn(period);
  if (limit == null) return null;
  var carried = 0;
  if (budget.rollover) {
    for (var past = shiftPeriod(period, -1); ; past = shiftPeriod(past, -1)) {
      final pastLimit = budget.limitIn(past);
      if (pastLimit == null) break;
      carried = checkedAdd(carried, checkedAdd(pastLimit, -spentIn(past)));
    }
  }
  final spent = spentIn(period);
  return BudgetStatus(
    limit: limit,
    carried: carried,
    spent: spent,
    projected: projectSpending(spent, period, today),
  );
}

int projectSpending(int spent, DateRange period, CalendarDate today) {
  if (spent <= 0 || !period.contains(today)) return spent;
  final elapsed = period.start.daysUntil(today) + 1;
  return checkedToInt(
    divideHalfEven(
      BigInt.from(spent) * BigInt.from(period.days),
      BigInt.from(elapsed),
    ),
  );
}
