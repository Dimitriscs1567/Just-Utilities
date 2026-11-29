import '../../../core/local_date.dart';

/// A stock split: from [date] on, each share is [numerator] / [denominator]
/// shares (10 / 1 for a 10-for-1 split, 1 / 10 for a reverse split).
class Split {
  const Split({
    required this.date,
    required this.numerator,
    required this.denominator,
  });

  factory Split.fromJson(Map<String, Object?> json) => Split(
    date: LocalDate.parse(json['date']! as String),
    numerator: (json['numerator']! as num).toDouble(),
    denominator: (json['denominator']! as num).toDouble(),
  );

  /// A symbol's splits from its record in the database's `splits` store
  /// (`{"splits": [split, …]}`).
  static List<Split> listFromJson(Map<String, Object?> json) => [
    for (final split in json['splits']! as List<Object?>)
      Split.fromJson(split! as Map<String, Object?>),
  ];

  /// The record of a symbol whose splits are [splits].
  static Map<String, Object?> listToJson(List<Split> splits) => {
    'splits': [for (final split in splits) split.toJson()],
  };

  /// The first trading day at the new share count (the ex-date).
  final LocalDate date;
  final double numerator;
  final double denominator;

  double get ratio => numerator / denominator;

  Map<String, Object?> toJson() => {
    'date': date.toString(),
    'numerator': numerator,
    'denominator': denominator,
  };

  @override
  bool operator ==(Object other) =>
      other is Split &&
      other.date == date &&
      other.numerator == numerator &&
      other.denominator == denominator;

  @override
  int get hashCode => Object.hash(date, numerator, denominator);

  @override
  String toString() => 'Split($date, $numerator:$denominator)';
}
