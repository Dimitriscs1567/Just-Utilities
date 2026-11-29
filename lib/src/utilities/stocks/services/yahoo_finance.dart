import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../../core/local_date.dart';
import '../domain/split.dart';

/// Where Yahoo Finance is reached: directly on native platforms, and on web
/// through the app's own origin at `/yahoo`, which the web server forwards
/// to Yahoo (browsers refuse Yahoo's responses: they have no CORS headers).
/// `--dart-define=YAHOO_URL=…` overrides both.
String get defaultYahooBaseUrl {
  const override = String.fromEnvironment('YAHOO_URL');
  if (override.isNotEmpty) return override;
  return kIsWeb ? '/yahoo' : 'https://query1.finance.yahoo.com';
}

/// A failed Yahoo Finance request; [message] can be shown to the user.
class YahooException implements Exception {
  const YahooException(this.message);

  /// What's wrong with an answer of [statusCode] whose body decodes to
  /// [json] (null when it isn't JSON): null for a good one (200, no
  /// `chart.error`), Yahoo's own `chart.error.description` when it gives
  /// one (404 "No data found, symbol may be delisted"), else the status.
  static YahooException? ofAnswer(Object? json, int statusCode) {
    if (json is Map<String, Object?>) {
      final error = (json['chart'] as Map<String, Object?>?)?['error'];
      if (statusCode == 200 && error == null) return null;
      if (error is Map<String, Object?> && error['description'] is String) {
        return YahooException(error['description']! as String);
      }
    }
    return YahooException('Yahoo Finance answered $statusCode');
  }

  final String message;

  @override
  String toString() => message;
}

/// One search result.
class SymbolMatch {
  const SymbolMatch({
    required this.symbol,
    required this.name,
    required this.exchange,
    required this.kind,
    required this.type,
  });

  /// Yahoo symbol, e.g. `VUAA.DE`.
  final String symbol;
  final String name;

  /// e.g. "XETRA".
  final String exchange;

  /// Yahoo's quote type: `EQUITY`, `ETF`, `MUTUALFUND`, `INDEX`,
  /// `CRYPTOCURRENCY`, `FUTURE`, `CURRENCY`, …
  final String kind;

  /// The kind as Yahoo writes it for people, e.g. "ETF", "Equity".
  final String type;

  /// The matches in Yahoo's search answer (its `quotes`, each with a
  /// `symbol`). Throws [YahooException] for an answer without them.
  static List<SymbolMatch> listFromJson(Map<String, Object?> json) {
    final quotes = json['quotes'];
    if (quotes is! List<Object?>) {
      throw const YahooException(
        "Yahoo Finance's search answer was unreadable",
      );
    }
    return [
      for (final quote in quotes.whereType<Map<String, Object?>>())
        ?SymbolMatch.fromJson(quote),
    ];
  }

  /// One quote of Yahoo's search answer; null when it has no symbol.
  static SymbolMatch? fromJson(Map<String, Object?> json) {
    final symbol = json['symbol'];
    if (symbol is! String) return null;
    return SymbolMatch(
      symbol: symbol,
      name:
          _cleanString(json['longname']) ??
          _cleanString(json['shortname']) ??
          symbol,
      exchange:
          _cleanString(json['exchDisp']) ??
          _cleanString(json['exchange']) ??
          '',
      kind: _cleanString(json['quoteType']) ?? '',
      type:
          _cleanString(json['typeDisp']) ??
          _cleanString(json['quoteType']) ??
          '',
    );
  }
}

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
          _cleanString(meta['longName']) ??
          _cleanString(meta['shortName']) ??
          symbol,
      exchange:
          _cleanString(meta['fullExchangeName']) ??
          _cleanString(meta['exchangeName']) ??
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

/// Yahoo Finance's public (unofficial, keyless) endpoints: symbol search and
/// daily charts with the latest price.
class YahooFinance {
  YahooFinance({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? defaultYahooBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  static const _timeout = Duration(seconds: 15);

  /// Symbols matching [query] (a name or a ticker) on every exchange.
  Future<List<SymbolMatch>> search(String query) async {
    final json = await _get('/v1/finance/search', {
      'q': query,
      'quotesCount': '10',
      'newsCount': '0',
      'listsCount': '0',
    });
    return SymbolMatch.listFromJson(json);
  }

  /// [symbol]'s latest price and its daily closes from [from] on.
  Future<YahooChart> chart(
    String symbol, {
    required LocalDate from,
    DateTime? now,
  }) async {
    final end = (now ?? DateTime.now()).toUtc().add(const Duration(days: 1));
    final json = await _get(
      '/v8/finance/chart/${Uri.encodeComponent(symbol)}',
      {
        'period1': '${from.startUtc.millisecondsSinceEpoch ~/ 1000}',
        'period2': '${end.millisecondsSinceEpoch ~/ 1000}',
        'interval': '1d',
        'events': 'split',
      },
    );
    try {
      return YahooChart.fromJson(symbol, json);
    } on YahooException {
      rethrow;
    } on Object {
      // An answer in a shape this code doesn't know.
      throw YahooException("Yahoo Finance's answer for $symbol was unreadable");
    }
  }

  void close() => _client.close();

  Future<Map<String, Object?>> _get(
    String path,
    Map<String, String> query,
  ) async {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query);
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(_timeout);
    } on TimeoutException {
      throw const YahooException("Yahoo Finance didn't answer");
    } on Exception {
      throw const YahooException("Couldn't reach Yahoo Finance");
    }
    Object? json;
    try {
      json = jsonDecode(response.body);
    } on FormatException {
      json = null;
    }
    if (YahooException.ofAnswer(json, response.statusCode) case final error?) {
      throw error;
    }
    return json! as Map<String, Object?>;
  }
}

/// A trimmed, non-empty string with single spaces (Yahoo's short names pad
/// with runs of them: "Vanguard S&P 500 UCITS ETF    R"), or null.
String? _cleanString(Object? value) {
  if (value is! String) return null;
  final cleaned = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  return cleaned.isEmpty ? null : cleaned;
}
