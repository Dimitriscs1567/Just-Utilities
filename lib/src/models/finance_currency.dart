/// The currencies Finances takes: every balance and salary is in one of
/// them, saved by its ISO code.
enum FinanceCurrency {
  sek('SEK'),
  eur('EUR');

  const FinanceCurrency(this.code);

  /// The ISO code, as saved: `SEK`.
  final String code;

  /// The currency whose code is [code]; null for one Finances doesn't take.
  static FinanceCurrency? fromCode(Object? code) {
    for (final currency in values) {
      if (currency.code == code) return currency;
    }
    return null;
  }
}
