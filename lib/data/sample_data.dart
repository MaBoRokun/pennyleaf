import 'dart:math';

import '../domain/budget.dart';
import '../domain/calendar_date.dart';
import '../domain/currency.dart';
import '../domain/entities.dart';
import '../domain/money.dart';
import '../domain/recurrence.dart';
import 'default_categories.dart';
import 'records.dart';

/// Twelve months of invented data that end on [today]. The same day and
/// language always give the same records.
List<Object> sampleRecords(CalendarDate today, String languageCode) {
  final random = Random(20262);
  final uk = languageCode == 'uk';
  String t(String en, String ukrainian) => uk ? ukrainian : en;
  final uah = Currency.of('UAH');
  final usd = Currency.of('USD');
  final first = today.addMonths(-11);
  final start = CalendarDate(first.year, first.month, 1);
  final records = <Object>[
    const Setting('baseCurrency', 'UAH'),
    const Setting('monthStartDay', '1'),
    ...defaultCategories(languageCode),
  ];

  Account account(
    int order,
    String id,
    String name,
    AccountType type,
    Currency currency,
    int opening,
    String icon,
    int color,
  ) => Account(
    id: id,
    name: name,
    type: type,
    currency: currency,
    openingMinor: opening,
    icon: icon,
    color: color,
    sortOrder: order,
  );
  records.addAll([
    account(
      0,
      'card',
      t('Main card', 'Основна картка'),
      AccountType.card,
      uah,
      1850000,
      'card',
      6,
    ),
    account(
      1,
      'cash',
      t('Cash', 'Готівка'),
      AccountType.cash,
      uah,
      320000,
      'wallet',
      0,
    ),
    account(
      2,
      'credit',
      t('Credit card', 'Кредитна картка'),
      AccountType.credit,
      uah,
      -450000,
      'credit',
      4,
    ),
    account(
      3,
      'savings',
      t('Savings', 'Заощадження'),
      AccountType.savings,
      usd,
      120000,
      'savings',
      2,
    ),
  ]);

  var number = 0;
  final entries = <Transaction>[];
  void add(
    CalendarDate date,
    TransactionKind kind,
    String accountId,
    int minor, {
    String? category,
    List<SplitPart>? splits,
    String payee = '',
    String note = '',
    List<String> tags = const [],
    String? to,
    int? toMinor,
    String? ruleId,
  }) {
    number++;
    if (date > today) return;
    entries.add(
      Transaction(
        id: ruleId == null ? 'sample-$number' : occurrenceId(ruleId, date),
        kind: kind,
        date: date,
        accountId: accountId,
        minor: minor,
        toAccountId: to,
        toMinor: toMinor,
        splits:
            splits ??
            [if (category != null) (categoryId: category, minor: minor)],
        payee: payee,
        note: note,
        tags: tags,
        ruleId: ruleId,
        createdAt: number,
      ),
    );
  }

  const expense = TransactionKind.expense;
  const income = TransactionKind.income;
  const transfer = TransactionKind.transfer;
  int between(int min, int max) => (min + random.nextInt(max - min)) * 100;

  for (var m = 0; m < 12; m++) {
    final month = start.addMonths(m);
    CalendarDate on(int day) => month.addDays(day - 1);
    final days = CalendarDate.daysInMonth(month.year, month.month);

    records.add(
      ExchangeRate(
        from: usd,
        to: uah,
        date: month,
        rate: Rate(4120 + m * 9, 2),
      ),
    );
    add(
      on(5),
      income,
      'card',
      4800000,
      category: 'salary',
      payee: t('Studio Nova', 'Студія Нова'),
    );
    if (random.nextInt(3) == 0) {
      add(
        on(18),
        income,
        'card',
        between(4000, 14000),
        category: 'freelance',
        payee: t('Landing page', 'Лендинг'),
      );
    }
    add(
      on(1),
      expense,
      'card',
      -1450000,
      category: 'rent',
      payee: t('Landlord', 'Орендодавець'),
      ruleId: 'rent',
    );
    add(
      on(9),
      expense,
      'card',
      -19900,
      category: 'subscriptions',
      payee: t('Music', 'Музика'),
      ruleId: 'music',
    );
    add(
      on(12),
      expense,
      'card',
      -between(1400, 3100),
      category: 'utilities',
      payee: t('City utilities', 'Міські послуги'),
    );
    add(
      on(14),
      expense,
      'card',
      -35000,
      category: 'internet',
      payee: t('Fiber One', 'Файбер'),
    );
    final dollars = between(80, 220);
    add(
      on(6),
      transfer,
      'card',
      -(dollars * (4120 + m * 9)) ~/ 100,
      to: 'savings',
      toMinor: dollars,
      note: t('Save first', 'Спершу заощадити'),
    );
    add(on(7), transfer, 'card', -between(3900, 4700), to: 'cash', toMinor: 0);

    for (var day = 1; day <= days; day++) {
      if (random.nextInt(5) < 3) {
        add(
          on(day),
          expense,
          random.nextInt(4) == 0 ? 'cash' : 'card',
          -between(140, 1100) - random.nextInt(100),
          category: 'groceries',
          payee: t(
            ['Fresh Market', 'Corner Shop', 'Green Basket'][random.nextInt(3)],
            ['Свіжий ринок', 'Крамниця', 'Зелений кошик'][random.nextInt(3)],
          ),
        );
      }
      if (random.nextInt(4) == 0) {
        add(
          on(day),
          expense,
          'card',
          -between(90, 620),
          category: 'cafes',
          payee: t('Café Lypa', 'Кафе «Липа»'),
          tags: [t('friends', 'друзі')],
        );
      }
      if (random.nextInt(6) == 0) {
        add(
          on(day),
          expense,
          'cash',
          -between(60, 260),
          category: random.nextBool() ? 'taxi' : 'transport',
        );
      }
    }
    if (random.nextInt(2) == 0) {
      add(
        on(20),
        expense,
        'credit',
        -between(900, 4200),
        category: 'clothes',
        payee: t('Weave', 'Ткач'),
      );
      add(on(25), transfer, 'card', -200000, to: 'credit', toMinor: 200000);
    }
    if (m % 3 == 1) {
      add(
        on(16),
        expense,
        'card',
        -between(500, 1900),
        category: 'health',
        payee: t('Pharmacy', 'Аптека'),
      );
    }
    if (m == 7) {
      add(
        on(10),
        expense,
        'credit',
        -1890000,
        category: 'travel',
        payee: t('Mountain weekend', 'Вихідні в горах'),
        tags: [t('vacation', 'відпустка')],
      );
    }
    if (m == 10) {
      final parts = [
        (categoryId: 'groceries', minor: -84000),
        (categoryId: 'gifts', minor: -61000),
        (categoryId: 'home', minor: -23500),
      ];
      add(
        on(2),
        expense,
        'card',
        -168500,
        splits: parts,
        payee: t('Department store', 'Універмаг'),
      );
      add(
        on(8),
        expense,
        'card',
        61000,
        category: 'gifts',
        payee: t('Department store', 'Універмаг'),
        note: t('Refund', 'Повернення'),
      );
    }
  }
  // Transfers in one currency always arrive in full.
  final fixed = [
    for (final e in entries)
      e.toMinor == 0
          ? Transaction(
              id: e.id,
              kind: e.kind,
              date: e.date,
              accountId: e.accountId,
              minor: e.minor,
              toAccountId: e.toAccountId,
              toMinor: -e.minor,
              createdAt: e.createdAt,
            )
          : e,
  ];

  RecurringRule rule(
    String id,
    int day,
    int minor,
    String category,
    String payee, {
    required bool automatic,
  }) => RecurringRule(
    id: id,
    schedule: Schedule(
      frequency: Frequency.monthly,
      start: start.addDays(day - 1),
    ),
    automatic: automatic,
    activeFrom: start,
    template: Transaction(
      id: '',
      kind: expense,
      date: start,
      accountId: 'card',
      minor: minor,
      splits: [(categoryId: category, minor: minor)],
      payee: payee,
    ),
  );
  Budget budget(
    String id,
    String? category,
    int minor, {
    bool rollover = false,
  }) => Budget(
    id: id,
    categoryId: category,
    currencyCode: 'UAH',
    rollover: rollover,
    limits: [(from: start, minor: minor)],
  );
  return records
    ..addAll([
      rule(
        'rent',
        1,
        -1450000,
        'rent',
        t('Landlord', 'Орендодавець'),
        automatic: true,
      ),
      rule(
        'music',
        9,
        -19900,
        'subscriptions',
        t('Music', 'Музика'),
        automatic: true,
      ),
      budget('b-all', null, 4500000),
      budget('b-food', 'food', 1400000),
      budget('b-transport', 'transport', 150000, rollover: true),
      budget('b-clothes', 'clothes', 250000),
    ])
    ..addAll(fixed);
}
