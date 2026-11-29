import 'local_date.dart';

/// The ECB's reference rates of one day: how many units of each currency one
/// euro buys.
class FxRates {
  const FxRates({
    required this.date,
    required this.perEuro,
    required this.fetchedAt,
  });

  /// The rates as the database's `fxRates` store keeps them ([toJson]).
  factory FxRates.fromJson(Map<String, Object?> json) {
    final rates = json['perEuro']! as Map<String, Object?>;
    return FxRates(
      date: LocalDate.parse(json['date']! as String),
      perEuro: {
        for (final MapEntry(:key, :value) in rates.entries)
          key: (value! as num).toDouble(),
      },
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(
        json['fetchedAt']! as int,
        isUtc: true,
      ),
    );
  }

  /// The rates in the Frankfurter API's answer
  /// (`{"date": "2026-11-27", "rates": {"USD": 1.05, …}}`), fetched at
  /// [fetchedAt]. Throws for an answer of another shape.
  factory FxRates.fromFrankfurter(
    Map<String, Object?> json, {
    required DateTime fetchedAt,
  }) {
    final rates = json['rates']! as Map<String, Object?>;
    return FxRates(
      date: LocalDate.parse(json['date']! as String),
      perEuro: {
        for (final MapEntry(:key, :value) in rates.entries)
          key: (value! as num).toDouble(),
      },
      fetchedAt: fetchedAt.toUtc(),
    );
  }

  /// The ECB publishes rates on working days; this is the day they're for.
  final LocalDate date;
  final Map<String, double> perEuro;
  final DateTime fetchedAt;

  Map<String, Object?> toJson() => {
    'date': date.toString(),
    'perEuro': perEuro,
    'fetchedAt': fetchedAt.millisecondsSinceEpoch,
  };
}

/// [amount] in [currency] converted to euros with [rates]; euros need no
/// rate. Null when there's no rate for [currency].
double? toEuro(double amount, String currency, FxRates? rates) {
  if (currency == 'EUR') return amount;
  final perEuro = rates?.perEuro[currency];
  if (perEuro == null || perEuro == 0) return null;
  return amount / perEuro;
}

/// [amount] in [from] converted to [to] with [rates], through the euro; a
/// currency needs no rate to itself. Null when a rate is missing.
double? convertMoney(double amount, String from, String to, FxRates? rates) {
  if (from == to) return amount;
  final euros = toEuro(amount, from, rates);
  if (euros == null || to == 'EUR') return euros;
  final perEuro = rates?.perEuro[to];
  if (perEuro == null || perEuro == 0) return null;
  return euros * perEuro;
}
