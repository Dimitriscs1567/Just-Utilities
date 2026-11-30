import '../shared/finance_currency.dart';

/// Finances' own setting: the currency its totals and charts are in (the
/// chip on its screen). Saved in the database's `financesSettings` store
/// under `settings`; until the user picks one there's no record.
class FinancesSettings {
  const FinancesSettings({required this.currency});

  factory FinancesSettings.fromJson(Map<String, Object?> json) =>
      FinancesSettings(currency: FinanceCurrency.fromCode(json['currency'])!);

  /// The currency totals, changes, averages and charts are in.
  final FinanceCurrency currency;

  Map<String, Object?> toJson() => {'currency': currency.code};

  @override
  bool operator ==(Object other) =>
      other is FinancesSettings && other.currency == currency;

  @override
  int get hashCode => currency.hashCode;
}
