import '../shared/finance_currency.dart';
import '../shared/year_month.dart';

/// The money in the bank at the end of a month, in the currency it was
/// typed in, and what was saved elsewhere ([otherSavings]: a fund, a
/// pension), which counts in the month's savings but not in the balance. A
/// one-off month (buying a flat, a gift) is left out of the savings
/// figures; the balance line keeps it.
class Balance {
  const Balance({
    this.id,
    required this.uuid,
    required this.month,
    required this.amount,
    required this.currency,
    this.otherSavings = 0,
    this.oneOff = false,
    this.note = '',
  });

  /// The balance the database's `balances` store keeps under [id].
  factory Balance.fromJson(int id, Map<String, Object?> json) => Balance(
    id: id,
    uuid: json['uuid']! as String,
    month: YearMonth.parse(json['month']! as String),
    amount: (json['amount']! as num).toDouble(),
    currency: FinanceCurrency.fromCode(json['currency'])!,
    otherSavings: (json['otherSavings']! as num).toDouble(),
    oneOff: json['oneOff']! as bool,
    note: json['note']! as String,
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final YearMonth month;
  final double amount;
  final FinanceCurrency currency;

  /// Money saved elsewhere since the balance before (0 or more, in
  /// [currency]): it counts in the month's savings, not in [amount].
  final double otherSavings;

  /// Whether the month is a one-off, left out of the savings figures.
  final bool oneOff;

  /// What the one-off was ("Bought the flat"); may be empty.
  final String note;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'month': month.toString(),
    'amount': amount,
    'currency': currency.code,
    'otherSavings': otherSavings,
    'oneOff': oneOff,
    'note': note,
  };

  Balance copyWith({int? id}) => Balance(
    id: id ?? this.id,
    uuid: uuid,
    month: month,
    amount: amount,
    currency: currency,
    otherSavings: otherSavings,
    oneOff: oneOff,
    note: note,
  );

  @override
  bool operator ==(Object other) =>
      other is Balance &&
      other.id == id &&
      other.uuid == uuid &&
      other.month == month &&
      other.amount == amount &&
      other.currency == currency &&
      other.otherSavings == otherSavings &&
      other.oneOff == oneOff &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
    id,
    uuid,
    month,
    amount,
    currency,
    otherSavings,
    oneOff,
    note,
  );

  @override
  String toString() =>
      'Balance($id, $month, $amount ${currency.code}'
      '${otherSavings == 0 ? '' : ', $otherSavings elsewhere'}'
      '${oneOff ? ', one-off' : ''})';
}
