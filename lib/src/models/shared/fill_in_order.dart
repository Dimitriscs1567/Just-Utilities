import 'dart:math' as math;

/// What filling [prices], in their order, with [paid] gives each: each takes
/// what's left of [paid], up to its price. Projects splits a payment between
/// a company's projects this way, Rent a rent's payments between its months.
List<double> fillInOrder(List<double> prices, double paid) {
  var left = paid;
  final parts = <double>[];
  for (final price in prices) {
    final part = math.min(left, math.max(0.0, price));
    parts.add(part);
    left -= part;
  }
  return parts;
}
