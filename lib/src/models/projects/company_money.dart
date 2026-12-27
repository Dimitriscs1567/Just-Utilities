import '../../utils/cents.dart';
import '../../utils/formatting.dart';
import '../shared/finance_currency.dart';

/// Writes a company's money the way Projects' pages show it: in the
/// currency picked on the chip. A company in the other one is converted at
/// today's ECB rate, and stays in its own until that rate is here.
///
/// The forms don't use it: what's typed in them is in the company's own
/// currency.
class CompanyMoney {
  /// [factor] is what an amount in [own] is multiplied by to be in
  /// [picked]; null while the rate is missing.
  CompanyMoney(
    this._formats, {
    required this.own,
    required this.picked,
    required double? factor,
  }) : waiting = factor == null,
       factor = factor ?? 1;

  final Formats _formats;

  /// The company's currency.
  final FinanceCurrency own;

  /// The one picked on the chip.
  final FinanceCurrency picked;

  /// Whether the rate to convert it at isn't here yet.
  final bool waiting;

  /// What the company's amounts are multiplied by to be in [shown].
  final double factor;

  /// Whether the picked currency isn't the company's, so it takes a rate.
  bool get needsRate => own != picked;

  /// The currency amounts are written in.
  FinanceCurrency get shown => waiting ? own : picked;

  /// [value], in the company's currency, as the pages show it. The
  /// company's own amounts have cents when there are any; converted ones,
  /// which move with the rate, are whole ("kr11,238"), but for the ones
  /// that would round to nothing.
  String amount(double value) {
    if (shown == own) return _formats.amount(value, own.code);
    final converted = value * factor;
    return converted.roundToDouble() == 0
        ? _formats.amount(toCents(converted), shown.code)
        : _formats.wholeMoney(converted, shown.code);
  }

  /// What an hour costs, to the cent: "€50/h", converted "kr561.90/h".
  String perHour(double rate) =>
      '${_formats.amount(toCents(rate * factor), shown.code)}/h';
}
