import '../shared/finance_currency.dart';

/// Projects' own setting: the currency its totals and the overview's charts
/// are in (the chip on its screen). Saved in the database's
/// `projectsSettings` store under `settings`; until the user picks one
/// there's no record.
class ProjectsSettings {
  const ProjectsSettings({required this.currency});

  factory ProjectsSettings.fromJson(Map<String, Object?> json) =>
      ProjectsSettings(currency: FinanceCurrency.fromCode(json['currency'])!);

  final FinanceCurrency currency;

  Map<String, Object?> toJson() => {'currency': currency.code};

  @override
  bool operator ==(Object other) =>
      other is ProjectsSettings && other.currency == currency;

  @override
  int get hashCode => currency.hashCode;
}
