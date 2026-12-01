import '../shared/finance_currency.dart';

/// Rent's own setting: the currency its totals and the overview's charts
/// are in (the chip on its screen). Saved in the database's `rentSettings`
/// store under `settings`; until the user picks one there's no record.
class RentSettings {
  const RentSettings({required this.currency});

  factory RentSettings.fromJson(Map<String, Object?> json) =>
      RentSettings(currency: FinanceCurrency.fromCode(json['currency'])!);

  final FinanceCurrency currency;

  Map<String, Object?> toJson() => {'currency': currency.code};

  @override
  bool operator ==(Object other) =>
      other is RentSettings && other.currency == currency;

  @override
  int get hashCode => currency.hashCode;
}
