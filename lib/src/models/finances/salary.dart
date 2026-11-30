import '../shared/finance_currency.dart';
import '../shared/year_month.dart';

/// A month's salary as the payslip shows it, net and gross, in the
/// currency it was typed in. The tax follows from them.
class Salary {
  const Salary({
    this.id,
    required this.uuid,
    required this.month,
    required this.net,
    required this.gross,
    required this.currency,
  });

  /// The salary the database's `salaries` store keeps under [id].
  factory Salary.fromJson(int id, Map<String, Object?> json) => Salary(
    id: id,
    uuid: json['uuid']! as String,
    month: YearMonth.parse(json['month']! as String),
    net: (json['net']! as num).toDouble(),
    gross: (json['gross']! as num).toDouble(),
    currency: FinanceCurrency.fromCode(json['currency'])!,
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final YearMonth month;

  /// What was paid out.
  final double net;

  /// Before tax.
  final double gross;
  final FinanceCurrency currency;

  double get tax => gross - net;

  /// The tax as a fraction of gross: 0.281 is 28.1%.
  double get taxFraction => gross == 0 ? 0 : tax / gross;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'month': month.toString(),
    'net': net,
    'gross': gross,
    'currency': currency.code,
  };

  Salary copyWith({int? id}) => Salary(
    id: id ?? this.id,
    uuid: uuid,
    month: month,
    net: net,
    gross: gross,
    currency: currency,
  );

  @override
  bool operator ==(Object other) =>
      other is Salary &&
      other.id == id &&
      other.uuid == uuid &&
      other.month == month &&
      other.net == net &&
      other.gross == gross &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(id, uuid, month, net, gross, currency);

  @override
  String toString() => 'Salary($id, $month, $net / $gross ${currency.code})';
}
