import '../../utils/cents.dart';
import '../../utils/formatting.dart';
import 'finance_currency.dart';

/// Writes the money of something that has a currency of its own (a Projects
/// company, a rent) the way its utility's pages show it: in the currency
/// picked on the chip. What's in the other one is converted at today's ECB
/// rate, and stays in its own until that rate is here.
///
/// The forms don't use it: what's typed in them is in the currency it's
/// saved in.
class ShownMoney {
  /// [factor] is what an amount in [own] is multiplied by to be in
  /// [picked]; null while the rate is missing.
  ShownMoney(
    this._formats, {
    required this.own,
    required this.picked,
    required double? factor,
  }) : waiting = factor == null,
       factor = factor ?? 1;

  final Formats _formats;

  /// The currency the amounts are in.
  final FinanceCurrency own;

  /// The one picked on the chip.
  final FinanceCurrency picked;

  /// Whether the rate to convert them at isn't here yet.
  final bool waiting;

  /// What the amounts are multiplied by to be in [shown].
  final double factor;

  /// Whether the picked currency isn't their own, so it takes a rate.
  bool get needsRate => own != picked;

  /// The currency they're written in.
  FinanceCurrency get shown => waiting ? own : picked;

  /// [value], in [own], as the pages show it: in its own currency with
  /// cents when there are any, else [converted].
  String amount(double value) => shown == own
      ? _formats.amount(value, own.code)
      : converted(value * factor);

  /// [value], in [shown] already, at a rate that moves: in whole units
  /// ("kr11,238"), unless that would say nothing ("€0.36").
  String converted(double value) => value.roundToDouble() == 0
      ? _formats.amount(toCents(value), shown.code)
      : _formats.wholeMoney(value, shown.code);

  /// Like [amount], but to the cent when it's converted too, for a small
  /// one that others are worked out from: what an hour costs, "kr561.90".
  String exact(double value) =>
      _formats.amount(toCents(value * factor), shown.code);
}
