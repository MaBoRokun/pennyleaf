/// ISO 4217 currency with its real number of minor-unit decimals.
final class Currency implements Comparable<Currency> {
  const Currency._(this.code, this.decimals);

  final String code;
  final int decimals;

  /// Minor units in one major unit: 100 for UAH, 1 for JPY, 1000 for KWD.
  int get minorPerMajor => switch (decimals) {
    0 => 1,
    2 => 100,
    _ => 1000,
  };

  static Currency? tryOf(String code) => _byCode[code.toUpperCase()];

  static Currency of(String code) =>
      tryOf(code) ?? (throw ArgumentError.value(code, 'code', 'Unknown'));

  static final List<Currency> all = List.unmodifiable(
    _byCode.values.toList()..sort(),
  );

  static final Map<String, Currency> _byCode = {
    for (final (decimals, codes) in _table)
      for (final code in codes.split(' ')) code: Currency._(code, decimals),
  };

  static const _table = [
    (0, 'BIF CLP DJF GNF ISK JPY KMF KRW PYG RWF UGX VND VUV XAF XOF XPF'),
    (3, 'BHD IQD JOD KWD LYD OMR TND'),
    (
      2,
      'AED AFN ALL AMD AOA ARS AUD AWG AZN BAM BBD BDT BMD BND BOB BRL BSD '
          'BTN BWP BYN BZD CAD CDF CHF CNY COP CRC CUP CVE CZK DKK DOP DZD '
          'EGP ERN ETB EUR FJD FKP GBP GEL GHS GIP GMD GTQ GYD HKD HNL HTG '
          'HUF IDR ILS INR IRR JMD KES KGS KHR KPW KYD KZT LAK LBP LKR LRD '
          'LSL MAD MDL MGA MKD MMK MNT MOP MRU MUR MVR MWK MXN MYR MZN NAD '
          'NGN NIO NOK NPR NZD PAB PEN PGK PHP PKR PLN QAR RON RSD RUB '
          'SAR SBD SCR SDG SEK SGD SHP SLE SOS SRD SSP STN SVC SYP SZL THB '
          'TJS TMT TOP TRY TTD TWD TZS UAH USD UYU UZS VES WST XCD YER ZAR '
          'ZMW',
    ),
  ];

  // Compared by value: sending an object to another isolate copies it.
  @override
  bool operator ==(Object other) => other is Currency && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  int compareTo(Currency other) => code.compareTo(other.code);

  @override
  String toString() => code;
}
