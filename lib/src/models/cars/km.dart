import '../../utils/formatting.dart';

// Kilometers have one decimal at most: 1250.5 km. They're doubles, so km
// added up or taken from each other are rounded back to one decimal before
// they're compared or kept.

/// [km] rounded to one decimal. Km added up get float noise (0.1 + 0.2 is
/// 0.30000000000000004); rounded, they're the number typed (0.3), so they
/// compare as they should.
double roundKm(double km) => (km * 10).roundToDouble() / 10;

/// [km] added up, rounded to one decimal (see [roundKm]).
double sumKm(Iterable<double> km) =>
    roundKm(km.fold(0.0, (sum, each) => sum + each));

/// Km typed in a form: a number of 0 or more with one decimal at most, with
/// a point or a comma as the decimal separator (1250.5, 1250,5; see
/// [parseDecimal]). Null for anything else, 1250.55 included.
double? parseKm(String text) {
  final km = parseDecimal(text);
  return km == null || roundKm(km) != km ? null : km;
}
