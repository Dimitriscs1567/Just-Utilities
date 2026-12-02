import '../shared/finance_currency.dart';

/// Cars' own setting: the currency its totals are in (the chip on its
/// screen). Saved in the database's `carsSettings` store under `settings`;
/// until the user picks one there's no record.
class CarsSettings {
  const CarsSettings({required this.currency});

  factory CarsSettings.fromJson(Map<String, Object?> json) =>
      CarsSettings(currency: FinanceCurrency.fromCode(json['currency'])!);

  final FinanceCurrency currency;

  Map<String, Object?> toJson() => {'currency': currency.code};

  @override
  bool operator ==(Object other) =>
      other is CarsSettings && other.currency == currency;

  @override
  int get hashCode => currency.hashCode;
}
