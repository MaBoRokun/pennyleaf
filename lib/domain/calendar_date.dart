/// A date on the calendar with no time and no time zone.
///
/// Arithmetic goes through UTC, where every day has 24 hours, so daylight
/// saving can never shift a result.
final class CalendarDate implements Comparable<CalendarDate> {
  factory CalendarDate(int year, int month, int day) {
    final utc = DateTime.utc(year, month, day);
    if (utc.month != month || utc.day != day || year < 1 || year > 9999) {
      throw ArgumentError('No such date: $year-$month-$day');
    }
    return CalendarDate._(year, month, day);
  }

  const CalendarDate._(this.year, this.month, this.day);

  /// The date that [moment] shows on a wall calendar in its own zone.
  CalendarDate.of(DateTime moment)
    : this._(moment.year, moment.month, moment.day);

  static CalendarDate parse(String text) =>
      tryParse(text) ?? (throw FormatException('Not a YYYY-MM-DD date', text));

  static CalendarDate? tryParse(String text) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (match == null) return null;
    final (y, m, d) = (
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
    if (y < 1 || m < 1 || m > 12 || d < 1 || d > daysInMonth(y, m)) return null;
    return CalendarDate._(y, m, d);
  }

  static int daysInMonth(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;

  final int year;
  final int month;
  final int day;

  /// 1 is Monday, 7 is Sunday.
  int get weekday => _utc.weekday;

  DateTime get _utc => DateTime.utc(year, month, day);

  /// Local midnight, for date pickers and formatters only.
  DateTime toLocalDateTime() => DateTime(year, month, day);

  CalendarDate addDays(int days) =>
      CalendarDate.of(DateTime.utc(year, month, day + days));

  /// Moves by whole months. A day that does not exist becomes the last day.
  CalendarDate addMonths(int months) {
    final first = DateTime.utc(year, month + months);
    final last = daysInMonth(first.year, first.month);
    return CalendarDate._(first.year, first.month, day < last ? day : last);
  }

  int daysUntil(CalendarDate other) => other._utc.difference(_utc).inDays;

  bool operator <(CalendarDate other) => compareTo(other) < 0;
  bool operator <=(CalendarDate other) => compareTo(other) <= 0;
  bool operator >(CalendarDate other) => compareTo(other) > 0;
  bool operator >=(CalendarDate other) => compareTo(other) >= 0;

  @override
  int compareTo(CalendarDate other) =>
      (year * 10000 + month * 100 + day) -
      (other.year * 10000 + other.month * 100 + other.day);

  @override
  bool operator ==(Object other) =>
      other is CalendarDate && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${'$year'.padLeft(4, '0')}-${'$month'.padLeft(2, '0')}-'
      '${'$day'.padLeft(2, '0')}';
}

/// An inclusive range of dates.
typedef DateRange = ({CalendarDate start, CalendarDate end});

extension DateRangeX on DateRange {
  bool contains(CalendarDate date) => date >= start && date <= end;

  int get days => start.daysUntil(end) + 1;
}
