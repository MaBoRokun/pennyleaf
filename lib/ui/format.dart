import 'package:intl/intl.dart';
import 'package:intl/number_symbols.dart';

import '../domain/calendar_date.dart';
import '../domain/currency.dart';
import '../domain/money.dart';

/// Turns values into text for one locale. It works on integer digits, so an
/// amount never passes through a `double`.
final class Formatter {
  /// Creating the formats below is slow compared with using them, and every
  /// list row needs them, so there is one formatter per locale.
  factory Formatter(String locale) => _cache[locale] ??= Formatter._(locale);

  Formatter._(this.locale)
    : _symbols = NumberFormat.decimalPattern(locale).symbols;

  static final _cache = <String, Formatter>{};

  final String locale;
  final NumberSymbols _symbols;
  late final _date = DateFormat.yMMMd(locale);
  late final _dayAndMonth = DateFormat.MMMd(locale);
  late final _weekday = DateFormat.MMMMEEEEd(locale);

  String get decimalSeparator => _symbols.DECIMAL_SEP;
  String get groupSeparator => _symbols.GROUP_SEP;

  static final _currencySymbols = <String, String>{};

  String symbol(Currency currency) => _currencySymbols[currency.code] ??=
      NumberFormat.simpleCurrency(name: currency.code).currencySymbol;

  /// `−1,234.50 ₴` or `−₴1,234.50`, as the locale prefers. [signed] adds a
  /// plus sign to positive amounts.
  String money(Money amount, {bool signed = false}) {
    final sign = amount.isNegative
        ? '\u2212'
        : signed && !amount.isZero
        ? '+'
        : '';
    final digits = number(amount.abs());
    final mark = symbol(amount.currency);
    // Letters next to digits need a space; symbols such as $ do not.
    final gap = RegExp(r'\p{L}$', unicode: true).hasMatch(mark) ? '\u00A0' : '';
    return symbolFirst ? '$sign$mark$gap$digits' : '$sign$digits\u00A0$mark';
  }

  bool get symbolFirst => _symbols.CURRENCY_PATTERN.startsWith('\u00A4');

  /// Digits as a person would type them into a field: no grouping.
  String input(Money amount) =>
      amount.toDecimalString().replaceAll('.', decimalSeparator);

  /// Digits only, with grouping and all decimals of the currency.
  String number(Money amount) {
    final plain = amount.abs().toDecimalString();
    final [whole, ...rest] = plain.split('.');
    final sign = amount.isNegative ? '\u2212' : '';
    return '$sign${_group(whole)}'
        '${rest.isEmpty ? '' : '$decimalSeparator${rest.single}'}';
  }

  String _group(String digits) {
    final parts = <String>[];
    for (var end = digits.length; end > 0; end -= 3) {
      parts.insert(0, digits.substring(end > 3 ? end - 3 : 0, end));
    }
    return parts.join(groupSeparator);
  }

  /// Short form for chart axes, such as `45K`. Whole units, rounded down.
  String compact(Money amount) {
    final major = amount.minor.abs() ~/ amount.currency.minorPerMajor;
    final sign = amount.isNegative ? '\u2212' : '';
    return sign + NumberFormat.compact(locale: locale).format(major);
  }

  String percent(int value) => '$value%';

  String date(CalendarDate date) => _date.format(date.toLocalDateTime());

  String dayAndMonth(CalendarDate date) =>
      _dayAndMonth.format(date.toLocalDateTime());

  String weekday(CalendarDate date) => toBeginningOfSentenceCase(
    _weekday.format(date.toLocalDateTime()),
    locale,
  );

  String monthShort(CalendarDate date) =>
      DateFormat.LLL(locale).format(date.toLocalDateTime());

  /// `March 2026` for calendar months, otherwise the two end dates.
  String period(DateRange range) {
    if (range.start.day == 1 && range.days >= 28 && range.days <= 31) {
      final text = DateFormat.yMMMM(locale)
          .format(range.start.toLocalDateTime());
      return toBeginningOfSentenceCase(text, locale);
    }
    return '${dayAndMonth(range.start)} – ${date(range.end)}';
  }
}
