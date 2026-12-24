import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/recurrence.dart';

import '../support/property.dart';

CalendarDate d(String text) => CalendarDate.parse(text);

void main() {
  group('CalendarDate', () {
    test('parses only real ISO dates', () {
      expect('${d('2026-02-28')}', '2026-02-28');
      for (final bad in [
        '2026-02-29',
        '2026-13-01',
        '2026-00-10',
        '2026-01-00',
        '0000-01-01',
        '2026-1-1',
        '03/04/2026',
      ]) {
        expect(CalendarDate.tryParse(bad), isNull, reason: bad);
      }
      expect(() => d('x'), throwsFormatException);
      expect(() => CalendarDate(2026, 2, 30), throwsArgumentError);
    });
    test('does arithmetic across months, years and leap days', () {
      expect(d('2026-12-31').addDays(1), d('2027-01-01'));
      expect(d('2028-02-28').addDays(1), d('2028-02-29'));
      expect(d('2026-01-31').addMonths(1), d('2026-02-28'));
      expect(d('2026-03-31').addMonths(-13), d('2025-02-28'));
      expect(d('2026-01-01').daysUntil(d('2027-01-01')), 365);
      expect(d('2026-12-24').weekday, DateTime.thursday);
    });
    test('compares and hashes by value', () {
      final (a, b) = (d('2026-01-31'), d('2026-02-01'));
      expect(
        [a < b, a <= a, b > a, b >= b, a > b],
        [true, true, true, true, false],
      );
      expect({a, d('2026-01-31')}, hasLength(1));
    });
    test('keeps the wall date of a moment', () {
      final local = DateTime(2026, 3, 29, 23, 59);
      expect(CalendarDate.of(local), d('2026-03-29'));
      expect(d('2026-03-29').toLocalDateTime(), DateTime(2026, 3, 29));
    });
    test('daylight saving changes do not shift days', () {
      // Europe switches on these dates; each step must be exactly one day.
      for (final start in ['2026-03-28', '2026-10-24']) {
        final date = d(start);
        for (var i = 0; i < 4; i++) {
          expect(date.daysUntil(date.addDays(i)), i);
        }
      }
    });
    test('ranges are inclusive', () {
      final range = (start: d('2026-02-01'), end: d('2026-02-28'));
      expect(range.days, 28);
      expect(range.contains(d('2026-02-28')), isTrue);
      expect(range.contains(d('2026-03-01')), isFalse);
    });
  });

  group('Schedule', () {
    List<String> all(Schedule s, String from, String to) => [
      for (final date in s.between(d(from), d(to))) '$date',
    ];

    test('the 31st returns after short months', () {
      final s = Schedule(frequency: Frequency.monthly, start: d('2026-01-31'));
      expect(all(s, '2026-01-01', '2026-05-31'), [
        '2026-01-31',
        '2026-02-28',
        '2026-03-31',
        '2026-04-30',
        '2026-05-31',
      ]);
    });
    test('29 February uses the 28th and returns in leap years', () {
      final s = Schedule(frequency: Frequency.yearly, start: d('2024-02-29'));
      expect(all(s, '2025-01-01', '2028-12-31'), [
        '2025-02-28',
        '2026-02-28',
        '2027-02-28',
        '2028-02-29',
      ]);
    });
    test('supports every N, end date and count', () {
      expect(
        all(
          Schedule(
            frequency: Frequency.weekly,
            interval: 2,
            start: d('2026-12-20'),
            until: d('2027-01-17'),
          ),
          '2026-01-01',
          '2030-01-01',
        ),
        ['2026-12-20', '2027-01-03', '2027-01-17'],
      );
      expect(
        all(
          Schedule(
            frequency: Frequency.daily,
            start: d('2026-01-01'),
            count: 3,
          ),
          '2026-01-02',
          '2026-12-31',
        ),
        ['2026-01-02', '2026-01-03'],
      );
    });
    test('finds the next occurrence', () {
      final s = Schedule(
        frequency: Frequency.yearly,
        interval: 4,
        start: d('2024-02-29'),
        until: d('2032-12-31'),
      );
      expect(s.nextOnOrAfter(d('2020-01-01')), d('2024-02-29'));
      expect(s.nextOnOrAfter(d('2024-03-01')), d('2028-02-29'));
      expect(s.nextOnOrAfter(d('2032-03-01')), isNull);
    });
    forAll('a window returns the same dates as filtering from the start', (r) {
      final start = d('2020-01-01').addDays(r.nextInt(800));
      final s = Schedule(
        frequency: Frequency.values[r.nextInt(4)],
        interval: 1 + r.nextInt(5),
        start: start,
        until: r.nextBool() ? start.addDays(r.nextInt(3000)) : null,
        count: r.nextBool() ? 1 + r.nextInt(200) : null,
      );
      final from = start.addDays(r.nextInt(2000) - 200);
      final to = from.addDays(r.nextInt(900));
      final window = s.between(from, to).toList();
      expect(
        window,
        s.between(start, to).where((date) => date >= from).toList(),
      );
      expect(window.toSet(), hasLength(window.length));
      expect(
        s.nextOnOrAfter(from),
        s.between(from, d('2090-01-01')).firstOrNull,
      );
    });
    test('occurrence IDs depend only on rule and date', () {
      expect(occurrenceId('r', d('2026-01-31')), 'r_2026-01-31');
    });
  });
}
