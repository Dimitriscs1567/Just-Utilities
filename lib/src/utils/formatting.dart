import 'package:intl/intl.dart';

import '../models/shared/local_date.dart';
import '../models/shared/year_month.dart';

/// How amounts, percentages, shares and dates are written: numbers in
/// [locale]'s format, dates in English.
class Formats {
  Formats(this.locale)
    : _percent = NumberFormat.decimalPercentPattern(
        locale: locale,
        decimalDigits: 2,
      ),
      _shares = NumberFormat.decimalPattern(locale)
        ..minimumFractionDigits = 0
        ..maximumFractionDigits = 8,
      _input = NumberFormat.decimalPattern(locale)
        ..minimumFractionDigits = 0
        ..maximumFractionDigits = 8
        ..turnOffGrouping();

  final String locale;
  final NumberFormat _percent;
  final NumberFormat _shares;
  final NumberFormat _input;
  final _currencies = <String, NumberFormat>{};
  final _wholeCurrencies = <String, NumberFormat>{};

  static final _date = DateFormat('d MMM y', 'en_US');
  static final _dayMonth = DateFormat('d MMM', 'en_US');
  static final _weekday = DateFormat('EEE', 'en_US');

  /// 8,955.06 € written the region's way, with the currency's symbol.
  String money(double value, String currency) =>
      _minus(_currency(currency).format(value));

  /// [money] with + or − in front.
  String signedMoney(double value, String currency) =>
      _sign(value) + money(value.abs(), currency);

  /// An amount in whole units of [currency], the region's way: 454 000 kr,
  /// €3,000.
  String wholeMoney(double value, String currency) =>
      _minus(_wholeCurrency(currency).format(value.roundToDouble() + 0.0));

  /// [wholeMoney] with + or − in front (none for what rounds to 0).
  String signedWholeMoney(double value, String currency) {
    final rounded = value.roundToDouble() + 0.0;
    return _sign(rounded) + wholeMoney(rounded.abs(), currency);
  }

  /// An amount with cents only when it has any, the region's way: €7,000,
  /// €112.50 (7 000 kr, 112,50 kr).
  String amount(double value, String currency) =>
      (value * 100).round() % 100 == 0
      ? wholeMoney(value, currency)
      : money(value, currency);

  /// Hours with up to two decimals: 1.5 h, 140 h (1,5 h in sv_SE).
  String hours(double hours) => '${_minus(_hours.format(hours))} h';

  late final _hours = NumberFormat.decimalPattern(locale)
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = 2;

  NumberFormat _wholeCurrency(String currency) => _wholeCurrencies.putIfAbsent(
    currency,
    () => NumberFormat.simpleCurrency(
      locale: locale,
      name: currency,
      decimalDigits: 0,
    ),
  );

  /// The currency's symbol in this region (€, $, £; the code when it has
  /// none).
  String currencySymbol(String currency) => _currency(currency).currencySymbol;

  NumberFormat _currency(String currency) => _currencies.putIfAbsent(
    currency,
    () => NumberFormat.simpleCurrency(locale: locale, name: currency),
  );

  /// A fraction as a percentage: 0.0931 is 9.31%.
  String percent(double fraction) => _minus(_percent.format(fraction));

  /// [percent] with + or − in front.
  String signedPercent(double fraction) =>
      _sign(fraction) + percent(fraction.abs());

  /// A fraction as a percentage with one decimal: 0.2807 is 28.1%.
  String shortPercent(double fraction) =>
      _minus(_shortPercent.format(fraction));

  late final _shortPercent = NumberFormat.decimalPercentPattern(
    locale: locale,
    decimalDigits: 1,
  );

  /// A yearly rate with only the decimals it needs: 8%, 7.5%, 15.28%.
  String rate(double fraction) => _minus(_rate.format(fraction));

  late final _rate = NumberFormat.decimalPercentPattern(
    locale: locale,
    decimalDigits: 2,
  )..minimumFractionDigits = 0;

  /// Shares with up to 8 decimals: 69.42986965.
  String shares(double shares) => _shares.format(shares);

  /// A number as a form field starts with it: no grouping, the region's
  /// decimal separator, up to 8 decimals.
  String input(double value) => _input.format(value);

  /// 25 Nov 2026.
  String date(LocalDate date) => _date.format(date.startUtc);

  /// 25 Nov.
  String dayMonth(LocalDate date) => _dayMonth.format(date.startUtc);

  /// [date] without its year when it's in [today]'s: "28 Oct", else
  /// "2 Sep 2021".
  String shortDate(LocalDate date, {required LocalDate today}) =>
      date.year == today.year ? dayMonth(date) : this.date(date);

  /// A whole number for a chart's axis: 8,000 (8.000 in el_GR).
  String axisNumber(double value) => _minus(_whole.format(value));

  /// A whole number in the region's grouping: 1,204 (1.204 in el_GR).
  String whole(int value) => _minus(_whole.format(value));

  /// Kilometers with their decimal only when they have one, in the
  /// region's format: 1,480 km, 1,480.5 km (1 480,5 km in sv_SE).
  String km(num km) => '${_minus(_km.format(km))} km';

  late final _km = NumberFormat.decimalPattern(locale)
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = 1;

  /// So many of something: "18 purchases", "1 chart".
  String count(int count, String one, String many) =>
      '${whole(count)} ${count == 1 ? one : many}';

  /// A percentage for a chart's axis, without decimals: 10%.
  String axisPercent(double fraction) => _minus(_wholePercent.format(fraction));

  /// A date for a chart's axis: "Nov 26" over long periods, "28 Nov" over
  /// short ones.
  String axisDate(LocalDate date, {required bool short}) =>
      (short ? _dayMonth : _monthYear).format(date.startUtc);

  /// Nov 2026.
  String monthYear(LocalDate date) => _monthYearLong.format(date.startUtc);

  /// Oct 2026.
  String month(YearMonth month) => monthYear(month.firstDay);

  /// October 2026.
  String longMonth(YearMonth month) =>
      _longMonthYear.format(month.firstDay.startUtc);

  /// Oct.
  String monthName(YearMonth month) =>
      _monthName.format(month.firstDay.startUtc);

  /// October.
  String longMonthName(YearMonth month) =>
      _longMonthName.format(month.firstDay.startUtc);

  late final _whole = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 0,
  );
  late final _wholePercent = NumberFormat.percentPattern(locale);
  static final _monthYear = DateFormat('MMM yy', 'en_US');
  static final _monthYearLong = DateFormat('MMM y', 'en_US');
  static final _longMonthYear = DateFormat('MMMM y', 'en_US');
  static final _monthName = DateFormat('MMM', 'en_US');
  static final _longMonthName = DateFormat('MMMM', 'en_US');

  /// A time in the device's 12- or 24-hour style: 09:14 or 9:14 AM.
  String time(DateTime time, {required bool use24h}) =>
      (use24h ? DateFormat.Hm('en_US') : DateFormat.jm('en_US')).format(time);

  /// When something happened, relative to [now]: "today 09:14",
  /// "yesterday 17:36", "27 Nov 17:36" (both in local time).
  String when(DateTime time, {required DateTime now, required bool use24h}) {
    final local = time.toLocal();
    final day = LocalDate.fromDateTime(local);
    final today = LocalDate.fromDateTime(now.toLocal());
    final clock = this.time(local, use24h: use24h);
    if (day == today) return 'today $clock';
    if (day == today.addDays(-1)) return 'yesterday $clock';
    return '${_dayMonth.format(local)} $clock';
  }

  /// Which session a price change belongs to, relative to [now]: "today",
  /// "yesterday", "on Fri" within a week, else "on 20 Nov".
  String session(DateTime marketTime, {required DateTime now}) {
    final local = marketTime.toLocal();
    final day = LocalDate.fromDateTime(local);
    final today = LocalDate.fromDateTime(now.toLocal());
    final daysAgo = day.daysUntil(today);
    if (daysAgo <= 0) return 'today';
    if (daysAgo == 1) return 'yesterday';
    if (daysAgo < 7) return 'on ${_weekday.format(local)}';
    return 'on ${_dayMonth.format(local)}';
  }

  static String _sign(double value) => value > 0
      ? '+'
      : value < 0
      ? '−'
      : '';

  /// The typographic minus instead of the hyphen intl writes.
  static String _minus(String text) => text.replaceAll('-', '−');
}

/// "a", "a and b", "a, b and c".
String joinWithAnd(List<String> items) => switch (items) {
  [] => '',
  [final only] => only,
  [...final first, final last] => '${first.join(', ')} and $last',
};

/// Reads a number typed in a form: either a point or a comma as the decimal
/// separator (530.92 and 530,92), and with both, the last one is the
/// decimal separator (1.234,56 and 1,234.56). Spaces are ignored. Null when
/// it isn't a plain positive or zero number.
double? parseDecimal(String text) {
  var value = text.replaceAll(RegExp(r"[\s  ']"), '');
  if (value.isEmpty) return null;
  final lastDot = value.lastIndexOf('.');
  final lastComma = value.lastIndexOf(',');
  if (lastDot >= 0 && lastComma >= 0) {
    final decimal = lastDot > lastComma ? '.' : ',';
    final grouping = decimal == '.' ? ',' : '.';
    value = value.replaceAll(grouping, '').replaceAll(decimal, '.');
  } else if (lastComma >= 0) {
    value = ','.allMatches(value).length > 1
        ? value.replaceAll(',', '')
        : value.replaceAll(',', '.');
  } else if (lastDot >= 0 && '.'.allMatches(value).length > 1) {
    value = value.replaceAll('.', '');
  }
  if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(value)) return null;
  return double.parse(value);
}
