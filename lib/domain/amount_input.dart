import 'currency.dart';
import 'money.dart';

enum AmountProblem {
  empty,
  notANumber,
  incomplete,
  tooManyDecimals,
  divisionByZero,
  tooLarge,
}

sealed class AmountResult {
  const AmountResult();
}

final class AmountValue extends AmountResult {
  const AmountValue(this.minor);
  final int minor;
}

final class AmountInvalid extends AmountResult {
  const AmountInvalid(this.problem);
  final AmountProblem problem;
}

/// Parses typed, pasted or keypad text such as `1 234,50 ₴` or `2+3×4`.
///
/// [groupSeparator] is the grouping character of the user's locale. It settles
/// the one ambiguous case, a single separator before exactly three digits:
/// `1,234` is 1234 in English and has too many decimals in Ukrainian.
AmountResult parseAmount(
  String text,
  Currency currency, {
  String groupSeparator = ',',
}) {
  final normalized = _normalize(text);
  if (normalized.isEmpty && text.trim().isNotEmpty) {
    return const AmountInvalid(AmountProblem.notANumber);
  }
  try {
    final minor = _Parser(normalized, currency, groupSeparator).parse();
    return minor.abs() > maxAmountMinor
        ? const AmountInvalid(AmountProblem.tooLarge)
        : AmountValue(minor);
  } on _Problem catch (e) {
    return AmountInvalid(e.problem);
  } on MoneyOverflow {
    return const AmountInvalid(AmountProblem.tooLarge);
  }
}

String _normalize(String text) => text
    // Spaces of every width and apostrophes only group digits.
    .replaceAll(RegExp("[\\s\u00A0\u2007\u2009\u202F'\u2019]"), '')
    .replaceAll('\u2212', '-')
    .replaceAll('×', '*')
    .replaceAll('÷', '/')
    // A currency symbol or code may lead, follow a sign, or trail the number.
    .replaceFirstMapped(RegExp(r'^([+\-]?)[^\d.,+\-*/]+'), (match) => match[1]!)
    .replaceFirst(RegExp(r'[^\d.,+\-*/]+\.?$'), '');

final class _Problem implements Exception {
  const _Problem(this.problem);
  final AmountProblem problem;
}

/// Exact fraction, so `10÷3×3` is 10 and not 9.99.
typedef _Fraction = ({BigInt n, BigInt d});

final class _Parser {
  _Parser(this._text, this._currency, this._groupSeparator);

  final String _text;
  final Currency _currency;
  final String _groupSeparator;
  int _pos = 0;

  int parse() {
    if (_text.isEmpty) throw const _Problem(AmountProblem.empty);
    final isExpression = _text.indexOf(RegExp(r'[+\-*/]'), 1) > 0;
    final value = _sum(strict: !isExpression);
    if (_pos < _text.length) throw const _Problem(AmountProblem.notANumber);
    return checkedToInt(
      divideHalfEven(value.n * BigInt.from(_currency.minorPerMajor), value.d),
    );
  }

  _Fraction _sum({required bool strict}) {
    var left = _product(strict: strict);
    while (_pos < _text.length && '+-'.contains(_text[_pos])) {
      final sign = _text[_pos++] == '+' ? BigInt.one : -BigInt.one;
      final right = _product(strict: strict);
      left = (
        n: left.n * right.d + sign * right.n * left.d,
        d: left.d * right.d,
      );
    }
    return left;
  }

  _Fraction _product({required bool strict}) {
    var left = _number(strict: strict);
    while (_pos < _text.length && '*/'.contains(_text[_pos])) {
      final multiply = _text[_pos++] == '*';
      final right = _number(strict: strict);
      if (!multiply && right.n == BigInt.zero) {
        throw const _Problem(AmountProblem.divisionByZero);
      }
      left = multiply
          ? (n: left.n * right.n, d: left.d * right.d)
          : (n: left.n * right.d, d: left.d * right.n);
    }
    return left;
  }

  _Fraction _number({required bool strict}) {
    if (_pos == _text.length) throw const _Problem(AmountProblem.incomplete);
    var sign = BigInt.one;
    if ('+-'.contains(_text[_pos])) {
      if (_text[_pos++] == '-') sign = -sign;
    }
    final literal = RegExp(r'[\d.,]*').matchAsPrefix(_text, _pos)![0]!;
    if (!literal.contains(RegExp(r'\d'))) {
      throw _Problem(
        _pos == _text.length
            ? AmountProblem.incomplete
            : AmountProblem.notANumber,
      );
    }
    // Longer input can never be a valid amount; stop before the arithmetic.
    if (literal.length > 40) throw const _Problem(AmountProblem.tooLarge);
    _pos += literal.length;
    final (whole, fraction) = _separate(literal);
    if (strict && fraction.length > _currency.decimals) {
      throw const _Problem(AmountProblem.tooManyDecimals);
    }
    return (
      n: sign * BigInt.parse('0$whole$fraction'),
      d: BigInt.from(10).pow(fraction.length),
    );
  }

  (String, String) _separate(String literal) {
    final last = literal.lastIndexOf(RegExp('[.,]'));
    if (last < 0) return (literal, '');
    final separator = literal[last];
    final other = separator == '.' ? ',' : '.';
    final repeats = literal.indexOf(separator) != last;
    final grouping =
        repeats ||
        (separator == _groupSeparator &&
            !literal.contains(other) &&
            literal.length - last == 4 &&
            last > 0 &&
            literal[0] != '0');
    if (grouping) {
      if (!RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(literal) ||
          literal.contains(other)) {
        throw const _Problem(AmountProblem.notANumber);
      }
      return (literal.replaceAll(separator, ''), '');
    }
    final whole = literal.substring(0, last);
    if (whole.contains(other) &&
        !RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(whole)) {
      throw const _Problem(AmountProblem.notANumber);
    }
    return (whole.replaceAll(other, ''), literal.substring(last + 1));
  }
}

/// Keys of the amount keypad, apart from the digits.
abstract final class AmountKey {
  static const separator = '.';
  static const backspace = '<';
  static const operators = ['÷', '×', '-', '+'];
}

/// The keypad text after one key press. Keys that would make the text invalid
/// are ignored, so the user cannot type a third decimal by accident. The text
/// always uses a decimal point; the display translates it.
String pressAmountKey(String text, String key, Currency currency) {
  if (key == AmountKey.backspace) {
    return text.isEmpty ? text : text.substring(0, text.length - 1);
  }
  final start = text.lastIndexOf(RegExp(r'[÷×+\-]')) + 1;
  final literal = text.substring(start);
  if (AmountKey.operators.contains(key)) {
    if (literal.isNotEmpty) return '$text$key';
    // The last operator can be changed, but nothing may start with one.
    return text.isEmpty ? text : '${text.substring(0, text.length - 1)}$key';
  }
  final point = literal.indexOf('.');
  if (key == AmountKey.separator) {
    if (point >= 0 || currency.decimals == 0) return text;
    return literal.isEmpty ? '${text}0.' : '$text.';
  }
  if (point >= 0) {
    return literal.length - point > currency.decimals ? text : '$text$key';
  }
  if (literal == '0') return '${text.substring(0, start)}$key';
  // 13 digits exceed the largest amount in every currency.
  return literal.length >= 13 ? text : '$text$key';
}
