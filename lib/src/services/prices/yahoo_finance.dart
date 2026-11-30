import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../models/shared/local_date.dart';
import '../../models/stocks/symbol_match.dart';
import '../../models/stocks/yahoo_chart.dart';
import '../../models/stocks/yahoo_exception.dart';

/// Where Yahoo Finance is reached: directly on native platforms, and on web
/// through the app's own origin at `/yahoo`, which the web server forwards
/// to Yahoo (browsers refuse Yahoo's responses: they have no CORS headers).
/// `--dart-define=YAHOO_URL=…` overrides both.
String get defaultYahooBaseUrl {
  const override = String.fromEnvironment('YAHOO_URL');
  if (override.isNotEmpty) return override;
  return kIsWeb ? '/yahoo' : 'https://query1.finance.yahoo.com';
}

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
