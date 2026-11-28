import '../../../core/local_date.dart';

/// One purchase of a stock as the broker shows it: the date, the amount paid
/// and the shares received, in the stock's currency. The price per share
/// follows from them.
class Purchase {
  const Purchase({
    this.id,
    required this.uuid,
    required this.stockId,
    required this.date,
    required this.amount,
    required this.shares,
  });

  factory Purchase.fromJson(int id, Map<String, Object?> json) => Purchase(
    id: id,
    uuid: json['uuid']! as String,
    stockId: json['stockId']! as int,
    date: LocalDate.parse(json['date']! as String),
    amount: (json['amount']! as num).toDouble(),
    shares: (json['shares']! as num).toDouble(),
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final int stockId;
  final LocalDate date;
  final double amount;
  final double shares;

  /// Price per share paid (before any later split).
  double get price => amount / shares;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'stockId': stockId,
    'date': date.toString(),
    'amount': amount,
    'shares': shares,
  };

  Purchase copyWith({
    int? id,
    int? stockId,
    LocalDate? date,
    double? amount,
    double? shares,
  }) {
    return Purchase(
      id: id ?? this.id,
      uuid: uuid,
      stockId: stockId ?? this.stockId,
      date: date ?? this.date,
      amount: amount ?? this.amount,
      shares: shares ?? this.shares,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Purchase &&
      other.id == id &&
      other.uuid == uuid &&
      other.stockId == stockId &&
      other.date == date &&
      other.amount == amount &&
      other.shares == shares;

  @override
  int get hashCode => Object.hash(id, uuid, stockId, date, amount, shares);

  @override
  String toString() => 'Purchase($id, stock $stockId, $date, $amount, $shares)';
}
