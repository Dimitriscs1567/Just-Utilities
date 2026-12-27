/// [value] to the cent, as money is paid: 59.375 is 59.38. It also drops
/// the noise that sums and differences of amounts carry in doubles
/// (0.1 + 0.2).
double toCents(double value) => (value * 100).roundToDouble() / 100;
