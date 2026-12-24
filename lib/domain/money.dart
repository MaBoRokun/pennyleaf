import 'currency.dart';

/// Largest absolute value of one entered amount, in minor units.
///
/// About 9,000 maximum-size amounts still add up below [maxSafeInteger], the
/// last integer that a web browser represents exactly.
const maxAmountMinor = 999999999999;

/// 2^53 - 1. Every sum is checked against it, on every platform.
const maxSafeInteger = 9007199254740991;

final class MoneyOverflow implements Exception {
  const MoneyOverflow();

  @override
  String toString() => 'MoneyOverflow: the total is too large to be exact';
}

/// Adds two minor-unit values, refusing results that are not exact on web.
int checkedAdd(int a, int b) {
  final sum = a + b;
  if (sum.abs() > maxSafeInteger) throw const MoneyOverflow();
  return sum;
}

int checkedSum(Iterable<int> values) => values.fold(0, checkedAdd);

/// The only rounding rule in the app: divide, ties go to the even neighbour.
BigInt divideHalfEven(BigInt numerator, BigInt denominator) {
  if (denominator.isNegative) {
    return divideHalfEven(-numerator, -denominator);
  }
  final quotient = numerator ~/ denominator;
  final twice = numerator.remainder(denominator).abs() * BigInt.two;
  final roundsAway =
      twice > denominator || (twice == denominator && quotient.isOdd);
  if (!roundsAway) return quotient;
  return numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one;
}

/// Converts to int, refusing values that are not exact on web.
int checkedToInt(BigInt value) {
  if (value.abs() > BigInt.from(maxSafeInteger)) throw const MoneyOverflow();
  return value.toInt();
}

/// An exact amount: an integer number of minor units in one currency.
final class Money implements Comparable<Money> {
  const Money(this.minor, this.currency);

  const Money.zero(this.currency) : minor = 0;

  final int minor;
  final Currency currency;

  bool get isZero => minor == 0;
  bool get isNegative => minor < 0;

  Money operator +(Money other) =>
      Money(checkedAdd(minor, _same(other).minor), currency);

  Money operator -(Money other) =>
      Money(checkedAdd(minor, -_same(other).minor), currency);

  Money operator -() => Money(-minor, currency);

  Money abs() => Money(minor.abs(), currency);

  /// Splits this amount in proportion to [weights]. The leftover minor units go
  /// to the first parts, so the parts always add up to this amount.
  List<Money> allocate(List<int> weights) {
    final total = weights.fold(BigInt.zero, (sum, w) => sum + BigInt.from(w));
    if (weights.any((w) => w < 0) || total == BigInt.zero) {
      throw ArgumentError.value(weights, 'weights', 'Must be >= 0, not all 0');
    }
    final whole = BigInt.from(minor.abs());
    final parts = [
      for (final w in weights) (whole * BigInt.from(w) ~/ total).toInt(),
    ];
    var left = minor.abs() - checkedSum(parts);
    for (var i = 0; left > 0; i++) {
      if (weights[i] == 0) continue;
      parts[i]++;
      left--;
    }
    return [for (final part in parts) Money(minor.sign * part, currency)];
  }

  Money _same(Money other) => other.currency == currency
      ? other
      : throw ArgumentError('Cannot combine $currency with ${other.currency}');

  @override
  int compareTo(Money other) => minor.compareTo(_same(other).minor);

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  /// Plain machine-readable form with a decimal point, used by CSV export.
  String toDecimalString() {
    final digits = minor.abs().toString().padLeft(currency.decimals + 1, '0');
    final cut = digits.length - currency.decimals;
    final sign = minor < 0 ? '-' : '';
    return currency.decimals == 0
        ? '$sign$digits'
        : '$sign${digits.substring(0, cut)}.${digits.substring(cut)}';
  }

  @override
  String toString() => '${toDecimalString()} $currency';
}

/// Exact decimal exchange rate: [value] / 10^[scale] units of the target
/// currency for one unit of the source currency.
final class Rate {
  Rate(this.value, this.scale) {
    if (value <= 0 || value > maxAmountMinor || scale < 0 || scale > maxScale) {
      throw ArgumentError('Invalid rate $value / 10^$scale');
    }
  }

  static const maxScale = 10;

  static Rate? tryParse(String text) {
    final match = RegExp(r'^(\d{1,12})(?:[.,](\d{1,10}))?$')
        .firstMatch(text.replaceAll(RegExp(r'\s'), ''));
    if (match == null) return null;
    final fraction = (match[2] ?? '').replaceFirst(RegExp(r'0+$'), '');
    final value = BigInt.parse('${match[1]}$fraction');
    if (value == BigInt.zero || value > BigInt.from(maxAmountMinor)) {
      return null;
    }
    return Rate(value.toInt(), fraction.length);
  }

  final int value;
  final int scale;

  Money convert(Money from, Currency to) {
    final numerator =
        BigInt.from(from.minor) *
        BigInt.from(value) *
        BigInt.from(to.minorPerMajor);
    final denominator =
        BigInt.from(10).pow(scale) * BigInt.from(from.currency.minorPerMajor);
    return Money(checkedToInt(divideHalfEven(numerator, denominator)), to);
  }

  @override
  bool operator ==(Object other) =>
      other is Rate && other.value == value && other.scale == scale;

  @override
  int get hashCode => Object.hash(value, scale);

  @override
  String toString() {
    final digits = value.toString().padLeft(scale + 1, '0');
    final cut = digits.length - scale;
    return scale == 0
        ? digits
        : '${digits.substring(0, cut)}.${digits.substring(cut)}';
  }
}
