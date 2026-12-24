import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart'
    show GlobalMaterialLocalizations, Locale;
import 'package:pennyleaf/app/filter_query.dart';
import 'package:pennyleaf/data/repositories/transactions_repository.dart';
import 'package:pennyleaf/domain/amount_input.dart';
import 'package:pennyleaf/domain/budget.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/ui/charts.dart';
import 'package:pennyleaf/ui/format.dart';

import 'support/property.dart';
import 'support/world.dart';

void main() {
  setUpAll(initializeDateFormatting);
  final en = Formatter('en');
  final uk = Formatter('uk');
  final jpy = Currency.of('JPY');

  test('writes amounts as each language expects', () {
    expect(en.money(Money(-123450, uah)), '\u2212₴1,234.50');
    expect(uk.money(Money(-123450, uah)), '\u22121\u00A0234,50\u00A0₴');
    expect(en.money(Money(5, uah), signed: true), '+₴0.05');
    expect(en.money(Money.zero(uah), signed: true), '₴0.00');
    expect(en.money(Money(1234567, jpy)), '¥1,234,567');
    expect(en.money(Money(100, Currency.of('CHF'))), 'CHF\u00A01.00');
    expect(uk.input(Money(1850000, uah)), '18500,00');
    expect(en.compact(Money(-4500000, uah)), '\u221245K');
  });

  forAll('any amount shown to a person can be read back', (r) {
    final minor = randomBetween(r, -maxAmountMinor, maxAmountMinor);
    for (final f in [en, uk]) {
      for (final currency in [uah, jpy, Currency.of('KWD')]) {
        final result = parseAmount(
          f.money(Money(minor, currency)),
          currency,
          groupSeparator: f.groupSeparator,
        );
        expect((result as AmountValue).minor, minor, reason: f.locale);
      }
    }
  });

  test('calendars start on the usual day of each language', () async {
    for (final (code, day) in [('uk', 1), ('en', 0)]) {
      final l10n = await GlobalMaterialLocalizations.delegate.load(
        Locale(code),
      );
      expect(l10n.firstDayOfWeekIndex, day);
    }
  });

  test('names months and custom periods', () {
    expect(en.period(budgetPeriod(d('2026-02-10'), 1)), 'February 2026');
    expect(
      en.period(budgetPeriod(d('2026-02-10'), 25)),
      'Jan 25 – Feb 24, 2026',
    );
    expect(uk.period(budgetPeriod(d('2026-02-10'), 1)), startsWith('Лютий'));
  });

  test('filters survive the way through a link', () {
    final filter = TransactionFilter(
      text: 'a&b=c',
      kind: TransactionKind.expense,
      accountId: 'x/y',
      categoryIds: const {'food', 'home'},
      tag: 'мітка',
      range: (start: d('2026-01-01'), end: d('2026-01-31')),
      minMinor: 5,
      maxMinor: 10,
    );
    final uri = Uri.parse(filteredTransactionsPath(filter, title: 'T'));
    expect(filterFromQuery(uri.queryParametersAll), filter);
    expect(uri.queryParameters['title'], 'T');
    expect(filterFromQuery(const {}).isEmpty, isTrue);
    expect(
      filterFromQuery(const {
        'from': ['2026-02-01'],
        'to': ['2026-01-01'],
      }).isEmpty,
      isTrue,
    );
  });

  forAll('a chart axis covers all values with few round steps', (r) {
    final values = List.generate(
      1 + r.nextInt(12),
      (_) => randomBetween(r, -maxAmountMinor, maxAmountMinor),
    );
    final axis = ValueAxis.around(values);
    expect(axis.ticks.length, inInclusiveRange(2, 6));
    for (final v in [...values, 0]) {
      expect(axis.fraction(v), inInclusiveRange(0, 1));
    }
  });
}
