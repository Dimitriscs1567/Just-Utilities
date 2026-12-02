/// The currencies Finances, Projects, Rent and Cars take: every balance and
/// salary, every Projects company, every rent and payment, and every car's
/// cost is in one of them, saved by its ISO code.
enum FinanceCurrency {
  sek('SEK'),
  eur('EUR');

  const FinanceCurrency(this.code);

  /// The ISO code, as saved: `SEK`.
  final String code;

  /// The other one: a car's cost is saved converted into it.
  FinanceCurrency get other => this == sek ? eur : sek;

  /// The currency whose code is [code]; null for one these utilities don't
  /// take.
  static FinanceCurrency? fromCode(Object? code) {
    for (final currency in values) {
      if (currency.code == code) return currency;
    }
    return null;
  }
}
