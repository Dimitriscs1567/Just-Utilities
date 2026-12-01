import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_utilities/src/models/shared/fx_rates.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/services/prices/frankfurter.dart';

import '../support/fake_yahoo.dart';

void main() {
  test('reads the latest rates per euro', () async {
    final client = RecordingClient(
      (_) async => http.Response(
        jsonEncode({
          'amount': 1.0,
          'base': 'EUR',
          'date': '2026-11-27',
          'rates': {'SEK': 11.208, 'USD': 1.0957},
        }),
        200,
      ),
    );
    final now = DateTime.utc(2026, 11, 28, 9);

    final rates = await Frankfurter(client: client).latest(now: now);

    expect(
      client.requests.single.toString(),
      'https://api.frankfurter.dev/v1/latest?base=EUR',
    );
    expect(rates.date, LocalDate.parse('2026-11-27'));
    expect(rates.perEuro, {'SEK': 11.208, 'USD': 1.0957});
    expect(rates.fetchedAt, now);
  });

  test(
    "reads a date's rates, which may be from the working day before",
    () async {
      final client = RecordingClient(
        (_) async => http.Response(
          jsonEncode({
            'amount': 1.0,
            'base': 'EUR',
            'date': '2026-11-27',
            'rates': {'SEK': 11.208},
          }),
          200,
        ),
      );

      final rates = await Frankfurter(client: client)
          .onDate(LocalDate.parse('2026-11-28'));

      expect(
        client.requests.single.toString(),
        'https://api.frankfurter.dev/v1/2026-11-28?base=EUR',
      );
      expect(rates.date, LocalDate.parse('2026-11-27'));
      expect(rates.perEuro, {'SEK': 11.208});
    },
  );

  test('reports a failed request', () async {
    final client = RecordingClient((_) async => http.Response('', 503));

    expect(
      () => Frankfurter(client: client).latest(),
      throwsA(
        isA<FxException>().having(
          (e) => e.message,
          'message',
          'The ECB rates answered 503',
        ),
      ),
    );
  });

  test('converts to euros, and euros need no rate', () {
    final rates = FxRates(
      date: LocalDate.parse('2026-11-27'),
      perEuro: const {'USD': 1.25},
      fetchedAt: DateTime.utc(2026, 11, 28),
    );

    expect(toEuro(100, 'USD', rates), 80);
    expect(toEuro(100, 'EUR', rates), 100);
    expect(toEuro(100, 'EUR', null), 100);
    expect(toEuro(100, 'GBP', rates), isNull);
    expect(toEuro(100, 'USD', null), isNull);
  });

  test('rates survive a round trip through JSON', () {
    final rates = FxRates(
      date: LocalDate.parse('2026-11-27'),
      perEuro: const {'USD': 1.0957},
      fetchedAt: DateTime.utc(2026, 11, 28, 9),
    );

    final copy = FxRates.fromJson(rates.toJson());

    expect(copy.date, rates.date);
    expect(copy.perEuro, rates.perEuro);
    expect(copy.fetchedAt, rates.fetchedAt);
  });
}
