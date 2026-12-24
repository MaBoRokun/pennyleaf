import 'package:flutter_test/flutter_test.dart';
import 'package:pennyleaf/domain/amount_input.dart';
import 'package:pennyleaf/domain/currency.dart';
import 'package:pennyleaf/domain/money.dart';

import '../support/property.dart';

final uah = Currency.of('UAH');
final jpy = Currency.of('JPY');
final kwd = Currency.of('KWD');

void main() {
  Object parse(String text, {Currency? currency, String group = ','}) =>
      switch (parseAmount(text, currency ?? uah, groupSeparator: group)) {
        AmountValue(:final minor) => minor,
        AmountInvalid(:final problem) => problem,
      };

  final cases = <String, Object>{
    '12.5': 1250,
    '12,5': 1250,
    '1 234,50 ₴': 123450,
    '1\u00A0234,50\u00A0₴': 123450,
    '1\u202F234,50 грн.': 123450,
    '\$1,234.50': 123450,
    '€1.234,50': 123450,
    "1'234.50": 123450,
    'UAH 7': 700,
    '1,234': 123400,
    '1,234,567': 123456700,
    '1.234.567,89': 123456789,
    '0,500': AmountProblem.tooManyDecimals,
    '1.234': AmountProblem.tooManyDecimals,
    '-5': -500,
    '\u2212₴1,234.50': -123450,
    '-USD 5': -500,
    '\u22125': -500,
    '+5': 500,
    '.5': 50,
    '5.': 500,
    '0': 0,
    '9999999999.99': maxAmountMinor,
    '10000000000': AmountProblem.tooLarge,
    '99999999999999999999': AmountProblem.tooLarge,
    '1${'0' * 50}': AmountProblem.tooLarge,
    '2+3×4': 1400,
    '10-4÷2': 800,
    '10÷3×3': 1000,
    '10÷3': 333,
    '0.125×1': 12,
    '5×-2': -1000,
    '100-10-5': 8500,
    '1÷0': AmountProblem.divisionByZero,
    '1÷0.00': AmountProblem.divisionByZero,
    '12+': AmountProblem.incomplete,
    '-': AmountProblem.incomplete,
    '': AmountProblem.empty,
    '  ': AmountProblem.empty,
    'abc': AmountProblem.notANumber,
    '₴': AmountProblem.notANumber,
    '1a2': AmountProblem.notANumber,
    '1+*2': AmountProblem.notANumber,
    '12,34,567': AmountProblem.notANumber,
    '1.2,345,678': AmountProblem.notANumber,
    '12.34,5': AmountProblem.notANumber,
  };
  for (final MapEntry(:key, :value) in cases.entries) {
    test('"$key" is $value', () => expect(parse(key), value));
  }

  test('one separator before three digits depends on the locale', () {
    expect(parse('1,234', group: ','), 123400);
    expect(parse('1,234', group: '\u00A0'), AmountProblem.tooManyDecimals);
    expect(parse('1,234', currency: kwd, group: '\u00A0'), 1234);
  });
  test('respects the decimals of the currency', () {
    expect(parse('5', currency: jpy), 5);
    expect(parse('5.5', currency: jpy), AmountProblem.tooManyDecimals);
    expect(parse('5.125', currency: kwd), 5125);
  });
  forAll('reads back every amount it prints', (r) {
    final currency = [uah, jpy, kwd][r.nextInt(3)];
    final minor = randomBetween(r, -maxAmountMinor, maxAmountMinor);
    expect(
      parse(Money(minor, currency).toDecimalString(), currency: currency),
      minor,
    );
  });

  group('keypad', () {
    String type(String keys, [Currency? currency]) => keys
        .split('')
        .fold('', (text, key) => pressAmountKey(text, key, currency ?? uah));

    test('builds only valid text', () {
      expect(type('12.345'), '12.34');
      expect(type('1.2.3'), '1.23');
      expect(type('.5'), '0.5');
      expect(type('007'), '7');
      expect(type('1.5', jpy), '15');
      expect(type('1' * 20), '1' * 13);
      expect(type('+5'), '5');
      expect(type('5+×3'), '5×3');
      expect(type('5+.5'), '5+0.5');
      expect(type('5+05'), '5+5');
      expect(type('12<<<3'), '3');
    });

    forAll('never produces text that is not a number', (r) {
      const keys = ['0', '1', '5', '9', '.', '<', '÷', '×', '-', '+'];
      var text = '';
      for (var i = 0; i < 30; i++) {
        text = pressAmountKey(text, keys[r.nextInt(keys.length)], uah);
        expect(
          parse(text),
          isNot(anyOf(AmountProblem.notANumber, AmountProblem.tooManyDecimals)),
          reason: text,
        );
      }
    });
  });
}
