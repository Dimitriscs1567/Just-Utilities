import '../../utils/text.dart';
import '../shared/local_date.dart';
import 'split.dart';
import 'yahoo_exception.dart';

/// A symbol's latest price and its daily closes since a date, with prices in
/// major currency units (Yahoo's pence and cents are converted).
class YahooChart {
  const YahooChart({
    required this.symbol,
    required this.name,
    required this.exchange,
    required this.currency,
    required this.price,
    required this.marketTime,
    required this.previousClose,
    required this.closes,
    required this.splits,
  });

  /// [symbol]'s chart in Yahoo's chart answer (`chart.result[0]`): its
  /// latest price, the daily closes by the exchange's local date, and the
  /// splits, in the currency's major unit (pence and cents are converted).
  /// Throws [YahooException] when it has no price, and other errors for an
  /// answer of another shape.
  factory YahooChart.fromJson(String symbol, Map<String, Object?> json) {
    final results = (json['chart'] as Map<String, Object?>?)?['result'];
    final result = results is List<Object?> && results.isNotEmpty
        ? results.first as Map<String, Object?>?
        : null;
    final meta = result?['meta'] as Map<String, Object?>?;
    final price = (meta?['regularMarketPrice'] as num?)?.toDouble();
    final marketSeconds = (meta?['regularMarketTime'] as num?)?.toInt();
    final rawCurrency = meta?['currency'] as String?;
    if (result == null ||
        meta == null ||
        price == null ||
        marketSeconds == null ||
        rawCurrency == null) {
      throw YahooException('Yahoo Finance has no price for $symbol');
    }
    final (currency, divisor) = normalizeCurrency(rawCurrency);
    // Yahoo's closes carry float noise (123.66999816894531 for 123.67), so
    // prices are rounded to the decimals Yahoo shows them with.
    final decimals = (meta['priceHint'] as num?)?.toInt();
    double major(num price) {
      final rounded = decimals == null
          ? price.toDouble()
          : double.parse(price.toStringAsFixed(decimals));
      return rounded / divisor;
    }

    final offset = (meta['gmtoffset'] as num?)?.toInt() ?? 0;
    LocalDate exchangeDate(int seconds) => LocalDate.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(
        (seconds + offset) * 1000,
        isUtc: true,
      ),
    );

    final timestamps = result['timestamp'] as List<Object?>? ?? const [];
    final quotes =
        (result['indicators'] as Map<String, Object?>?)?['quote']
            as List<Object?>?;
    final closesJson = quotes == null || quotes.isEmpty
        ? const <Object?>[]
        : (quotes.first as Map<String, Object?>?)?['close'] as List<Object?>? ??
              const [];
    final closes = <LocalDate, double>{};
    for (var i = 0; i < timestamps.length && i < closesJson.length; i++) {
      final (timestamp, close) = (timestamps[i], closesJson[i]);
      if (timestamp is num && close is num) {
        closes[exchangeDate(timestamp.toInt())] = major(close);
      }
    }

    final splitsJson =
        (result['events'] as Map<String, Object?>?)?['splits']
            as Map<String, Object?>?;
    final splits = [
      for (final split
          in (splitsJson?.values ?? const <Object?>[])
              .whereType<Map<String, Object?>>())
        if ((split['date'], split['numerator'], split['denominator']) case (
          final num date,
          final num numerator,
          final num denominator,
        ))
          if (numerator > 0 && denominator > 0)
            Split(
              date: exchangeDate(date.toInt()),
              numerator: numerator.toDouble(),
              denominator: denominator.toDouble(),
            ),
    ]..sort((a, b) => a.date.compareTo(b.date));

    final marketDate = exchangeDate(marketSeconds);
    LocalDate? previousDate;
    for (final date in closes.keys) {
      if (date.isBefore(marketDate) &&
          (previousDate == null || date.isAfter(previousDate))) {
        previousDate = date;
      }
    }

    return YahooChart(
      symbol: meta['symbol'] as String? ?? symbol,
      name:
          singleSpaced(meta['longName']) ??
          singleSpaced(meta['shortName']) ??
          symbol,
      exchange:
          singleSpaced(meta['fullExchangeName']) ??
          singleSpaced(meta['exchangeName']) ??
          '',
      currency: currency,
      price: major(price),
      marketTime: DateTime.fromMillisecondsSinceEpoch(
        marketSeconds * 1000,
        isUtc: true,
      ),
      previousClose: previousDate == null ? null : closes[previousDate],
      closes: closes,
      splits: splits,
    );
  }

  final String symbol;
  final String name;
  final String exchange;

  /// ISO 4217 code.
  final String currency;

  final double price;

  /// When [price] was set (UTC).
  final DateTime marketTime;

  /// The last close before [marketTime]'s trading day, if the chart reaches
  /// back that far.
  final double? previousClose;

  /// Daily closes by the exchange's local date.
  final Map<LocalDate, double> closes;

  /// Splits in the chart's period, by date.
  final List<Split> splits;
}

/// Yahoo quotes some markets in a minor unit: London in pence (`GBp` or
/// `GBX`), Johannesburg in cents (`ZAc`), Tel Aviv in agorot (`ILA`). Returns
/// the ISO code of the major unit and what to divide prices by.
(String, int) normalizeCurrency(String currency) => switch (currency) {
  'GBp' || 'GBX' => ('GBP', 100),
  'ZAc' => ('ZAR', 100),
  'ILA' => ('ILS', 100),
  _ => (currency.toUpperCase(), 1),
};
