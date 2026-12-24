import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/domain/calendar_date.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/entities.dart';
import 'package:pennyleaf/domain/money.dart';
import 'package:pennyleaf/domain/recurrence.dart';

import '../support/property.dart';

final day = CalendarDate(2026, 1, 31);

Transaction tx({
  TransactionKind kind = TransactionKind.expense,
  int minor = -100,
  List<SplitPart>? splits,
  String? to,
  int? toMinor,
  String payee = '',
  List<String> tags = const [],
}) => Transaction(
  id: 't',
  kind: kind,
  date: day,
  accountId: 'a',
  minor: minor,
  splits: splits ?? [(categoryId: 'c', minor: minor)],
  toAccountId: to,
  toMinor: toMinor,
  payee: payee,
  tags: tags,
);

void main() {
  test('accepts valid transactions of every kind', () {
    expect(validateTransaction(tx()), isNull);
    expect(validateTransaction(tx(minor: 100)), isNull, reason: 'refund');
    expect(
      validateTransaction(
        tx(kind: TransactionKind.transfer, splits: [], to: 'b', toMinor: 5),
      ),
      isNull,
    );
    expect(
      validateTransaction(tx(kind: TransactionKind.adjustment, splits: [])),
      isNull,
    );
  });

  test('explains every problem', () {
    const transfer = TransactionKind.transfer;
    final cases = {
      tx(minor: 0): TransactionProblem.zeroAmount,
      tx(minor: -maxAmountMinor - 1): TransactionProblem.amountTooLarge,
      tx(payee: 'x' * 121): TransactionProblem.textTooLong,
      tx(tags: ['']): TransactionProblem.textTooLong,
      tx(kind: transfer, splits: []): TransactionProblem.missingReceiver,
      tx(kind: transfer, to: 'a', toMinor: 100): TransactionProblem.sameAccount,
      tx(kind: transfer, to: 'b', toMinor: -1):
          TransactionProblem.wrongTransferSign,
      tx(splits: []): TransactionProblem.missingCategory,
      tx(splits: [(categoryId: 'c', minor: -99)]):
          TransactionProblem.splitMismatch,
      tx(splits: [(categoryId: 'c', minor: -100), (categoryId: 'd', minor: 0)]):
          TransactionProblem.splitMismatch,
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      expect(validateTransaction(key), value);
    }
  });

  group('rescaleSplits', () {
    final uah = Currency.of('UAH');
    test('keeps proportions and drops parts that vanish', () {
      final splits = [
        (categoryId: 'a', minor: -75),
        (categoryId: 'b', minor: -25),
      ];
      expect(rescaleSplits(splits, -200, uah), [
        (categoryId: 'a', minor: -150),
        (categoryId: 'b', minor: -50),
      ]);
      expect(rescaleSplits(splits, -1, uah), [(categoryId: 'a', minor: -1)]);
      expect(rescaleSplits([], -1, uah), isEmpty);
    });
    forAll('always matches the new total', (r) {
      final splits = List.generate(
        1 + r.nextInt(10),
        (i) => (categoryId: '$i', minor: -randomBetween(r, 1, 1000000)),
      );
      final total = -randomBetween(r, 1, maxAmountMinor);
      expect(
        checkedSum(rescaleSplits(splits, total, uah).map((s) => s.minor)),
        total,
      );
    });
  });

  test('a rule creates occurrences from its template', () {
    final rule = RecurringRule(
      id: 'r',
      schedule: Schedule(frequency: Frequency.monthly, start: day),
      template: tx(payee: 'Rent', tags: ['home']),
      automatic: true,
      activeFrom: CalendarDate(2026, 2, 1),
    );
    final due = rule.dueThrough(CalendarDate(2026, 3, 31)).toList();
    expect(due, [CalendarDate(2026, 2, 28), CalendarDate(2026, 3, 31)]);
    final created = rule.occurrence(due.first, createdAt: 7);
    expect(created.id, 'r_2026-02-28');
    expect(
      (created.payee, created.ruleId, created.createdAt),
      ('Rent', 'r', 7),
    );
    expect(validateTransaction(created), isNull);
  });

  test('names and rates carry their data', () {
    final rate = ExchangeRate(
      from: Currency.of('USD'),
      to: Currency.of('UAH'),
      date: day,
      rate: Rate(41, 0),
    );
    expect(rate.id, 'USD_UAH_2026-01-31');
    final account = Account(
      id: 'a',
      name: 'Cash',
      type: AccountType.cash,
      currency: Currency.of('UAH'),
    );
    expect((account.openingMinor, account.archived), (0, false));
    const category = Category(
      id: 'c',
      name: 'Food',
      kind: CategoryKind.expense,
    );
    expect((category.parentId, category.deleted), (null, false));
  });
}
