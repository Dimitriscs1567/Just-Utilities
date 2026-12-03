import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/cars/km.dart';

void main() {
  test('typed km have one decimal at most, with a point or a comma', () {
    expect(parseKm('1250'), 1250);
    expect(parseKm('1250.5'), 1250.5);
    expect(parseKm('1250,5'), 1250.5);
    expect(parseKm(' 1 250,5 '), 1250.5);
    expect(parseKm('1,250.5'), 1250.5);
    expect(parseKm('1250.50'), 1250.5);
    expect(parseKm('0.3'), 0.3);
    expect(parseKm('0'), 0);
    expect(parseKm('1250.55'), isNull);
    // A lone comma is the decimal separator: 1.25.
    expect(parseKm('1,25'), isNull);
    expect(parseKm(''), isNull);
    expect(parseKm('-5'), isNull);
    expect(parseKm('km'), isNull);
  });

  test('km added up or taken from each other are rounded to one decimal', () {
    // Doubles get float noise...
    expect(0.1 + 0.7, isNot(0.8));
    expect(1390 - 940.2, isNot(449.8));
    // ...which rounding takes away, giving the number typed.
    expect(sumKm([0.1, 0.7]), 0.8);
    expect(roundKm(1390 - 940.2), 449.8);
    expect(sumKm([8000, 600, 500.3, 449.8, 1500]), 11050.1);
    expect(sumKm(const []), 0);
  });
}
