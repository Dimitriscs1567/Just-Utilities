import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/domain/split.dart';

/// A Yahoo chart response shaped like the real one: one bar per close at
/// 09:00 exchange time, and the latest price in `meta`.
String chartBody({
  required String symbol,
  required double price,
  required DateTime marketTime,
  String currency = 'EUR',
  int gmtoffset = 3600,
  Map<LocalDate, double> closes = const {},
  List<Split> splits = const [],
}) {
  int barTime(LocalDate date) =>
      date.startUtc.millisecondsSinceEpoch ~/ 1000 + 9 * 3600 - gmtoffset;
  final dates = closes.keys.toList()..sort();
  return jsonEncode({
    'chart': {
      'result': [
        {
          'meta': {
            'currency': currency,
            'symbol': symbol,
            'fullExchangeName': 'XETRA',
            'gmtoffset': gmtoffset,
            'regularMarketPrice': price,
            'regularMarketTime': marketTime.millisecondsSinceEpoch ~/ 1000,
            'longName': '$symbol long name',
          },
          'timestamp': [for (final date in dates) barTime(date)],
          'events': {
            'splits': {
              for (final split in splits)
                '${barTime(split.date)}': {
                  'date': barTime(split.date),
                  'numerator': split.numerator,
                  'denominator': split.denominator,
                  'splitRatio': '${split.numerator}:${split.denominator}',
                },
            },
          },
          'indicators': {
            'quote': [
              {
                'close': [for (final date in dates) closes[date]],
              },
            ],
          },
        },
      ],
      'error': null,
    },
  });
}

/// Yahoo's answer for an unknown symbol.
final notFoundBody = jsonEncode({
  'chart': {
    'result': null,
    'error': {
      'code': 'Not Found',
      'description': 'No data found, symbol may be delisted',
    },
  },
});

/// A client that answers every request with [respond] and records it.
class RecordingClient extends MockClient {
  RecordingClient(Future<http.Response> Function(http.Request) respond)
    : this._(respond, []);

  RecordingClient._(
    Future<http.Response> Function(http.Request) respond,
    this.requests,
  ) : super((request) {
        requests.add(request.url);
        return respond(request);
      });

  final List<Uri> requests;
}

/// A client for tests that must not reach the network.
final offlineClient = MockClient(
  (request) => throw StateError('Unexpected request to ${request.url}'),
);

/// The UTC epoch seconds of [date]'s midnight, as Yahoo's period1.
String period(LocalDate date) =>
    '${date.startUtc.millisecondsSinceEpoch ~/ 1000}';
