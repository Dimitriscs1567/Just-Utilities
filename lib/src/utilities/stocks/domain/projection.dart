import '../../../core/local_date.dart';

/// How a projection's value grows each year.
enum GrowthMethod {
  /// The total return spread over the money's average time invested (the
  /// sheet's "Projected 50").
  holdingTime,

  /// The total return used as a yearly rate ("Projected 50 (from profit)").
  totalReturn,

  /// A yearly rate the user types in ("Projected 50 (8%)").
  fixedRate,
}

/// A projection of the overall ([stockId] null) or of one stock to a target
/// date, starting from today's value.
class Projection {
  const Projection({
    this.id,
    required this.uuid,
    required this.name,
    this.stockId,
    required this.targetDate,
    required this.method,
    this.fixedRate,
    this.monthly = 0,
  });

  factory Projection.fromJson(int id, Map<String, Object?> json) => Projection(
    id: id,
    uuid: json['uuid']! as String,
    name: json['name']! as String,
    stockId: json['stockId'] as int?,
    targetDate: LocalDate.parse(json['targetDate']! as String),
    method: GrowthMethod.values.byName(json['method']! as String),
    fixedRate: (json['fixedRate'] as num?)?.toDouble(),
    monthly: (json['monthly'] as num?)?.toDouble() ?? 0,
  );

  /// The database key on this device; null until saved.
  final int? id;

  /// Its id on every device; a backup is imported by it.
  final String uuid;
  final String name;

  /// The stock it projects; null for the overall.
  final int? stockId;
  final LocalDate targetDate;
  final GrowthMethod method;

  /// The yearly rate as a fraction (0.08 for 8 %), for [GrowthMethod.fixedRate].
  final double? fixedRate;

  /// Added every month from next month until [targetDate], in the
  /// projection's currency (€ for the overall); 0 for none.
  final double monthly;

  Map<String, Object?> toJson() => {
    'uuid': uuid,
    'name': name,
    'stockId': stockId,
    'targetDate': targetDate.toString(),
    'method': method.name,
    'fixedRate': fixedRate,
    'monthly': monthly,
  };

  @override
  bool operator ==(Object other) =>
      other is Projection &&
      other.id == id &&
      other.uuid == uuid &&
      other.name == name &&
      other.stockId == stockId &&
      other.targetDate == targetDate &&
      other.method == method &&
      other.fixedRate == fixedRate &&
      other.monthly == monthly;

  @override
  int get hashCode => Object.hash(
    id,
    uuid,
    name,
    stockId,
    targetDate,
    method,
    fixedRate,
    monthly,
  );

  @override
  String toString() => 'Projection($id, $name)';
}
