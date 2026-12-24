import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/domain/budget.dart';
import 'package:pennyleaf/domain/calendar_date.dart';

import '../support/property.dart';

CalendarDate d(String text) => CalendarDate.parse(text);
DateRange range(String a, String b) => (start: d(a), end: d(b));

void main() {
  test('periods follow the start day', () {
    expect(
      budgetPeriod(d('2026-02-27'), 28),
      range('2026-01-28', '2026-02-27'),
    );
    expect(
      budgetPeriod(d('2026-02-28'), 28),
      range('2026-02-28', '2026-03-27'),
    );
    expect(budgetPeriod(d('2026-12-31'), 1), range('2026-12-01', '2026-12-31'));
    expect(
      budgetPeriod(d('2027-01-05'), 10),
      range('2026-12-10', '2027-01-09'),
    );
    expect(() => budgetPeriod(d('2026-01-01'), 29), throwsRangeError);
  });

  forAll('periods cover every day exactly once', (r) {
    final startDay = 1 + r.nextInt(28);
    final date = d('2024-01-01').addDays(r.nextInt(2000));
    final period = budgetPeriod(date, startDay);
    expect(period.contains(date), isTrue);
    expect(shiftPeriod(period, 1).start, period.end.addDays(1));
    expect(shiftPeriod(shiftPeriod(period, 1), -1), period);
    expect(budgetPeriod(period.end, startDay), period);
  });

  Budget budget(List<BudgetLimit> limits, {bool rollover = false}) =>
      Budget(id: 'b', currencyCode: 'UAH', limits: limits, rollover: rollover);

  final jan = range('2026-01-01', '2026-01-31');
  final april = shiftPeriod(jan, 3);

  test('changing a limit mid-period keeps earlier periods', () {
    final first = budget([(from: d('2026-01-01'), minor: 1000)]);
    final march = shiftPeriod(jan, 2);
    final once = budget(first.withLimit(march, 2000));
    final twice = budget(once.withLimit(march, 3000));
    expect(twice.limits, hasLength(2));
    expect(twice.limitIn(jan), 1000);
    expect(twice.limitIn(march), 3000);
    expect(twice.limitIn(april), 3000);
    expect(twice.limitIn(shiftPeriod(jan, -1)), isNull);
  });

  test('rollover adds up over empty and overspent periods', () {
    final b = budget([(from: d('2026-01-01'), minor: 1000)], rollover: true);
    BudgetStatus status(Map<int, int> spent) => budgetStatus(
      b,
      period: april,
      today: d('2026-04-30'),
      spentIn: (p) => spent[p.start.month] ?? 0,
    )!;
    expect(status({}).carried, 3000);
    expect(status({1: 4500, 4: 200}).carried, -1500);
    expect(status({1: 4500, 4: 200}).remaining, -700);
    expect(status({1: 4500, 4: 200}).alert, BudgetAlert.over);
  });

  test('without rollover only this period counts', () {
    final status = budgetStatus(
      budget([(from: d('2026-01-01'), minor: 1000)]),
      period: april,
      today: d('2026-04-15'),
      spentIn: (_) => 799,
    )!;
    expect((status.carried, status.remaining), (0, 201));
    expect(status.projected, 1598);
    expect(status.alert, BudgetAlert.none);
  });

  test('there is no status before the first limit', () {
    expect(
      budgetStatus(
        budget([(from: d('2026-05-01'), minor: 1)]),
        period: april,
        today: april.start,
        spentIn: (_) => 0,
      ),
      isNull,
    );
  });

  test('alerts at 80 and 100 percent', () {
    BudgetAlert alert(int spent, {int limit = 1000}) => BudgetStatus(
      limit: limit,
      carried: 0,
      spent: spent,
      projected: spent,
    ).alert;
    expect(alert(799), BudgetAlert.none);
    expect(alert(800), BudgetAlert.near);
    expect(alert(1000), BudgetAlert.over);
    expect(alert(1, limit: 0), BudgetAlert.over);
    expect(alert(0, limit: 0), BudgetAlert.none);
  });

  test('refunds larger than spending increase what remains', () {
    final status = budgetStatus(
      budget([(from: d('2026-01-01'), minor: 1000)]),
      period: jan,
      today: d('2026-01-10'),
      spentIn: (_) => -300,
    )!;
    expect(status.remaining, 1300);
    expect(status.projected, -300);
    expect(status.alert, BudgetAlert.none);
  });

  test('projection applies only inside the period', () {
    expect(projectSpending(310, jan, d('2026-01-31')), 310);
    expect(projectSpending(310, jan, d('2026-02-01')), 310);
    expect(projectSpending(10, jan, d('2026-01-01')), 310);
  });
}
