import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/shared/fx_rates.dart';
import '../../models/shared/local_date.dart';

/// A failed rates request; [message] can be shown to the user.
class FxException implements Exception {
  const FxException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The European Central Bank's daily reference rates from the Frankfurter
/// API (free, no key, and it allows browsers, so web calls it directly).
class Frankfurter {
  Frankfurter({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _api = 'https://api.frankfurter.dev/v1';
  static final _latest = Uri.parse('$_api/latest?base=EUR');
  static const _timeout = Duration(seconds: 15);

  /// The latest rates for every currency the ECB publishes.
  Future<FxRates> latest({DateTime? now}) => _fetch(_latest, now);

  /// The rates of [date]: the ECB's of that day, or of the last working day
  /// before it when it has none (a weekend, a holiday, or a day whose rates
  /// aren't out yet: the ECB publishes them at about 16:00 CET).
  /// [FxRates.date] says which day they're from.
  Future<FxRates> onDate(LocalDate date, {DateTime? now}) =>
      _fetch(Uri.parse('$_api/$date?base=EUR'), now);

  Future<FxRates> _fetch(Uri uri, DateTime? now) async {
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(_timeout);
    } on TimeoutException {
      throw const FxException("The ECB rates didn't arrive");
    } on Exception {
      throw const FxException("Couldn't reach the ECB rates");
    }
    if (response.statusCode != 200) {
      throw FxException('The ECB rates answered ${response.statusCode}');
    }
    try {
      return FxRates.fromFrankfurter(
        jsonDecode(response.body) as Map<String, Object?>,
        fetchedAt: now ?? DateTime.now(),
      );
    } on Object {
      throw const FxException('The ECB rates came in an unknown format');
    }
  }

  void close() => _client.close();
}
