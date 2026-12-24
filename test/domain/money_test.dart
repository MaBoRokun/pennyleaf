import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/money.dart';

import '../support/property.dart';

final uah = Currency.of('UAH');
final jpy = Currency.of('JPY');
final kwd = Currency.of('KWD');

void main() {
  group('Currency', () {
    test('knows real decimals', () {
      expect((jpy.decimals, jpy.minorPerMajor), (0, 1));
      expect((uah.decimals, uah.minorPerMajor), (2, 100));
      expect((kwd.decimals, kwd.minorPerMajor), (3, 1000));
      expect('$uah', 'UAH');
    });
    test('looks up codes', () {
      expect(Currency.tryOf('uah'), uah);
      expect(Currency.tryOf('XXX'), isNull);
      expect(() => Currency.of('nope'), throwsArgumentError);
      expect(Currency.all.first.code, 'AED');
      expect(
        Currency.all.map((c) => c.code),
        everyElement(matches(RegExp(r'^[A-Z]{3}$'))),
      );
    });
  });

  test('equality survives a copy to another isolate', () async {
    final copy = await Isolate.run(() => Money(5, Currency.of('UAH')));
    expect(copy, Money(5, uah));
    expect({copy.currency, uah}, hasLength(1));
  });

  group('Money', () {
    test('does arithmetic in one currency', () {
      final a = Money(150, uah);
      expect(a + Money(50, uah), Money(200, uah));
      expect(a - Money(200, uah), Money(-50, uah));
      expect(-a, Money(-150, uah));
      expect((-a).abs(), a);
      expect((-a).isNegative, isTrue);
      expect(Money.zero(uah).isZero, isTrue);
      expect(a.compareTo(Money(1, uah)), isPositive);
      expect({a, Money(150, uah)}, hasLength(1));
    });
    test('refuses to mix currencies', () {
      expect(() => Money(1, uah) + Money(1, jpy), throwsArgumentError);
      expect(() => Money(1, uah).compareTo(Money(1, jpy)), throwsArgumentError);
    });
    test('refuses totals a browser cannot represent', () {
      expect(checkedAdd(maxSafeInteger - 1, 1), maxSafeInteger);
      expect(
        () => checkedAdd(maxSafeInteger, 1),
        throwsA(isA<MoneyOverflow>()),
      );
      expect(
        () => checkedToInt(BigInt.from(maxSafeInteger) + BigInt.one),
        throwsA(isA<MoneyOverflow>()),
      );
      expect('${const MoneyOverflow()}', contains('too large'));
    });
    test('prints exact decimals', () {
      expect('${Money(-5, uah)}', '-0.05 UAH');
      expect('${Money(123450, uah)}', '1234.50 UAH');
      expect('${Money(-7, jpy)}', '-7 JPY');
      expect('${Money(1, kwd)}', '0.001 KWD');
    });
    test('allocate gives leftovers to the first non-zero parts', () {
      expect(Money(100, uah).allocate([1, 1, 1]).map((m) => m.minor), [
        34,
        33,
        33,
      ]);
      expect(Money(-100, uah).allocate([0, 1, 1, 1]).map((m) => m.minor), [
        0,
        -34,
        -33,
        -33,
      ]);
      expect(() => Money(1, uah).allocate([0, 0]), throwsArgumentError);
      expect(() => Money(1, uah).allocate([-1, 2]), throwsArgumentError);
    });
    forAll('allocated parts always equal the total', (r) {
      final minor = randomBetween(r, -maxAmountMinor, maxAmountMinor);
      final weights = List.generate(
        1 + r.nextInt(12),
        (_) => randomBetween(r, 0, maxAmountMinor),
      )..add(1);
      final parts = Money(minor, uah).allocate(weights);
      expect(checkedSum(parts.map((p) => p.minor)), minor);
      expect(
        parts.any((p) => p.minor.sign == -minor.sign && minor != 0),
        false,
      );
    });
  });

  group('rounding', () {
    BigInt b(int v) => BigInt.from(v);
    test('sends ties to the even neighbour', () {
      for (final (n, d, expected) in [
        (5, 2, 2),
        (7, 2, 4),
        (-5, 2, -2),
        (-7, 2, -4),
        (7, -2, -4),
        (8, 3, 3),
        (7, 3, 2),
        (-8, 3, -3),
      ]) {
        expect(divideHalfEven(b(n), b(d)), b(expected), reason: '$n/$d');
      }
    });
  });

  group('Rate', () {
    test('parses exactly and trims zeros', () {
      expect(Rate.tryParse('41,2500'), Rate(4125, 2));
      expect(Rate.tryParse('1 000'), Rate(1000, 0));
      expect('${Rate.tryParse('0.0243')}', '0.0243');
      expect('${Rate(42, 0)}', '42');
      expect({Rate(1, 0), Rate(1, 0)}, hasLength(1));
    });
    test('rejects what is not a positive rate', () {
      for (final text in [
        '',
        '0',
        '0.000',
        '-1',
        'abc',
        '1.2.3',
        '1.${'1' * 11}',
      ]) {
        expect(Rate.tryParse(text), isNull, reason: text);
      }
      expect(Rate.tryParse('999999999999.99'), isNull);
      expect(() => Rate(0, 0), throwsArgumentError);
      expect(() => Rate(1, 11), throwsArgumentError);
    });
    test('converts between currencies with different decimals', () {
      final rate = Rate(15025, 2); // 1 USD = 150.25 JPY
      expect(
        rate.convert(Money(200, Currency.of('USD')), jpy),
        Money(300, jpy),
      );
      expect(
        rate.convert(Money(600, Currency.of('USD')), jpy),
        Money(902, jpy),
      );
      expect(Rate(5, 1).convert(Money(1, kwd), kwd), Money(0, kwd));
      expect(
        () => Rate(maxAmountMinor, 0).convert(Money(maxAmountMinor, jpy), jpy),
        throwsA(isA<MoneyOverflow>()),
      );
    });
  });
}
