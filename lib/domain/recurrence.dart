import 'calendar_date.dart';

enum Frequency { daily, weekly, monthly, yearly }

/// When a recurring transaction happens. Occurrences are always computed from
/// [start], so a rule on the 31st returns to the 31st after a short month.
final class Schedule {
  const Schedule({
    required this.frequency,
    required this.start,
    this.interval = 1,
    this.until,
    this.count,
  }) : assert(interval > 0, 'interval must be positive'),
       assert(count == null || count > 0, 'count must be positive');

  final Frequency frequency;
  final CalendarDate start;
  final int interval;

  /// Last allowed date, inclusive.
  final CalendarDate? until;

  /// Total number of occurrences, counted from [start].
  final int? count;

  CalendarDate _at(int index) => switch (frequency) {
    Frequency.daily => start.addDays(index * interval),
    Frequency.weekly => start.addDays(index * interval * 7),
    Frequency.monthly => start.addMonths(index * interval),
    Frequency.yearly => start.addMonths(index * interval * 12),
  };

  /// Occurrences with `from <= date <= to`, in order.
  Iterable<CalendarDate> between(CalendarDate from, CalendarDate to) sync* {
    for (var i = _firstIndexNear(from); count == null || i < count!; i++) {
      final date = _at(i);
      if (date > to || (until != null && date > until!)) return;
      if (date >= from) yield date;
    }
  }

  CalendarDate? nextOnOrAfter(CalendarDate from) {
    // The longest gap is `interval` years; leap days cannot lengthen it.
    final start = from > this.start ? from : this.start;
    return between(from, start.addMonths(12 * interval + 1)).firstOrNull;
  }

  /// An index at or slightly before the first occurrence on or after [from],
  /// so an old daily rule does not walk through years of dates.
  int _firstIndexNear(CalendarDate from) {
    if (from <= start) return 0;
    final months = (from.year - start.year) * 12 + from.month - start.month;
    return switch (frequency) {
      Frequency.daily => start.daysUntil(from) ~/ interval,
      Frequency.weekly => start.daysUntil(from) ~/ (interval * 7),
      Frequency.monthly => months ~/ interval,
      Frequency.yearly => months ~/ (interval * 12),
    };
  }
}

/// The transaction ID for one occurrence. Two launches or two devices that
/// create the same occurrence produce the same ID, so it exists once.
String occurrenceId(String ruleId, CalendarDate date) => '${ruleId}_$date';
