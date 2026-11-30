import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/stocks/split.dart';
import 'package:just_utilities/src/models/stocks/yahoo_exception.dart';
import 'package:just_utilities/src/services/prices/yahoo_finance.dart';

import '../support/fake_yahoo.dart';

YahooFinance yahooAnswering(String body, {int status = 200}) => YahooFinance(
  client: RecordingClient((_) async => http.Response(body, status)),
  baseUrl: 'https://yahoo.test',
);

String fixture(String name) =>
    File('test/stocks/fixtures/$name').readAsStringSync();

void main() {
  group('chart', () {
    test('reads a real response: price, closes by exchange date, previous '
        'close', () async {
      final yahoo = yahooAnswering(fixture('chart_vuaa_de.json'));

      final chart = await yahoo.chart(
        'VUAA.DE',
        from: LocalDate.parse('2026-11-21'),
      );

      expect(chart.symbol, 'VUAA.DE');
      expect(chart.name, 'Vanguard S&P 500 UCITS ETF USD Accumulation');
      expect(chart.exchange, 'XETRA');
      expect(chart.currency, 'EUR');
      expect(chart.price, 128.98);
      expect(chart.marketTime, DateTime.utc(2026, 11, 27, 16, 36, 11));
      expect(chart.closes.keys.map((d) => d.toString()), [
        '2026-11-23',
        '2026-11-24',
        '2026-11-25',
        '2026-11-26',
        '2026-11-27',
      ]);
      expect(
        chart.closes[LocalDate.parse('2026-11-25')],
        123.67, // 123.66999816894531 in the response, rounded to priceHint
      );
      expect(chart.previousClose, 127.66);
      expect(chart.splits, isEmpty);
    });

    test('reads the splits in a real response', () async {
      final yahoo = yahooAnswering(fixture('chart_nvda_split.json'));

      final chart = await yahoo.chart(
        'NVDA',
        from: LocalDate.parse('2024-06-01'),
      );

      expect(chart.currency, 'USD');
      expect(chart.splits, [
        Split(
          date: LocalDate.parse('2024-06-10'),
          numerator: 10,
          denominator: 1,
        ),
      ]);
      expect(chart.closes.length, 10);
      expect(chart.closes[LocalDate.parse('2024-06-10')], 121.79);
    });

    test('asks for daily closes with splits from the given date', () async {
      final client = RecordingClient(
        (_) async => http.Response(fixture('chart_vuaa_de.json'), 200),
      );
      final yahoo = YahooFinance(client: client, baseUrl: 'https://yahoo.test');

      await yahoo.chart(
        'VUAA.DE',
        from: LocalDate.parse('2025-06-23'),
        now: DateTime.utc(2026, 11, 28, 10),
      );

      final uri = client.requests.single;
      expect(uri.host, 'yahoo.test');
      expect(uri.path, '/v8/finance/chart/VUAA.DE');
      expect(uri.queryParameters, {
        'period1': period(LocalDate.parse('2025-06-23')),
        'period2':
            '${DateTime.utc(2026, 11, 29, 10).millisecondsSinceEpoch ~/ 1000}',
        'interval': '1d',
        'events': 'split',
      });
    });

    test('on web, it asks its own origin at /yahoo', () async {
      final client = RecordingClient(
        (_) async => http.Response(fixture('chart_vuaa_de.json'), 200),
      );
      final yahoo = YahooFinance(client: client, baseUrl: '/yahoo');

      await yahoo.chart('VUAA.DE', from: LocalDate.parse('2026-11-21'));

      final uri = client.requests.single;
      expect(uri.hasScheme, isFalse);
      expect(uri.path, '/yahoo/v8/finance/chart/VUAA.DE');
    });

    test('converts prices quoted in pence to pounds', () async {
      final yahoo = yahooAnswering(
        chartBody(
          symbol: 'BARC.L',
          currency: 'GBp',
          gmtoffset: 0,
          price: 412.5,
          marketTime: DateTime.utc(2026, 11, 27, 16, 30),
          closes: {
            LocalDate.parse('2026-11-26'): 400,
            LocalDate.parse('2026-11-27'): 412.5,
          },
        ),
      );

      final chart = await yahoo.chart(
        'BARC.L',
        from: LocalDate.parse('2026-11-20'),
      );

      expect(chart.currency, 'GBP');
      expect(chart.price, closeTo(4.125, 1e-9));
      expect(chart.previousClose, closeTo(4.0, 1e-9));
    });

    test("passes on Yahoo's error message", () async {
      final yahoo = yahooAnswering(notFoundBody, status: 404);

      expect(
        () => yahoo.chart('NOPE.XX', from: LocalDate.parse('2026-11-20')),
        throwsA(
          isA<YahooException>().having(
            (e) => e.message,
            'message',
            'No data found, symbol may be delisted',
          ),
        ),
      );
    });

    test('reports a refused request by its status', () async {
      final yahoo = yahooAnswering('Too Many Requests', status: 429);

      expect(
        () => yahoo.chart('VUAA.DE', from: LocalDate.parse('2026-11-20')),
        throwsA(
          isA<YahooException>().having(
            (e) => e.message,
            'message',
            'Yahoo Finance answered 429',
          ),
        ),
      );
    });

    test('reports a network failure', () async {
      final yahoo = YahooFinance(
        client: RecordingClient(
          (_) async => throw http.ClientException('Failed host lookup'),
        ),
        baseUrl: 'https://yahoo.test',
      );

      expect(
        () => yahoo.chart('VUAA.DE', from: LocalDate.parse('2026-11-20')),
        throwsA(
          isA<YahooException>().having(
            (e) => e.message,
            'message',
            "Couldn't reach Yahoo Finance",
          ),
        ),
      );
    });
  });

  test('search lists symbols with their names, exchanges and types', () async {
    final client = RecordingClient(
      (_) async => http.Response(
        jsonEncode({
          'quotes': [
            {
              'exchange': 'GER',
              'shortname': 'Vanguard S&P 500 UCITS ETF    R',
              'quoteType': 'ETF',
              'symbol': 'VUAA.DE',
              'longname': 'Vanguard S&P 500 UCITS ETF USD Accumulation',
              'exchDisp': 'XETRA',
              'typeDisp': 'ETF',
            },
            {'exchange': 'MIL', 'quoteType': 'ETF', 'symbol': 'VUAA.MI'},
            {
              'shortname': 'Vanguard S&P 500 UCITS ETF    R',
              'quoteType': 'ETF',
              'symbol': 'VUAA.MU',
              'exchDisp': 'Munich',
            },
            {'shortname': 'S&P 500', 'quoteType': 'INDEX', 'symbol': '^GSPC'},
            {'name': 'not a quote'},
          ],
        }),
        200,
      ),
    );
    final yahoo = YahooFinance(client: client, baseUrl: 'https://yahoo.test');

    final matches = await yahoo.search('VUAA');

    expect(client.requests.single.path, '/v1/finance/search');
    expect(client.requests.single.queryParameters['q'], 'VUAA');
    expect(matches.map((m) => m.symbol), [
      'VUAA.DE',
      'VUAA.MI',
      'VUAA.MU',
      '^GSPC',
    ]);
    expect(matches.map((m) => m.kind), ['ETF', 'ETF', 'ETF', 'INDEX']);
    expect(matches.first.name, 'Vanguard S&P 500 UCITS ETF USD Accumulation');
    expect(matches.first.exchange, 'XETRA');
    expect(matches.first.type, 'ETF');
    expect(matches[1].name, 'VUAA.MI');
    expect(matches[1].exchange, 'MIL');
    expect(matches[2].name, 'Vanguard S&P 500 UCITS ETF R');
  });
}
