import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/local_date.dart';
import '../domain/fx_rates.dart';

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

  static final _latest = Uri.parse(
    'https://api.frankfurter.dev/v1/latest?base=EUR',
  );
  static const _timeout = Duration(seconds: 15);

  /// The latest rates for every currency the ECB publishes.
  Future<FxRates> latest({DateTime? now}) async {
    final http.Response response;
    try {
      response = await _client.get(_latest).timeout(_timeout);
    } on TimeoutException {
      throw const FxException("The ECB rates didn't arrive");
    } on Exception {
      throw const FxException("Couldn't reach the ECB rates");
    }
    if (response.statusCode != 200) {
      throw FxException('The ECB rates answered ${response.statusCode}');
    }
    try {
      final json = jsonDecode(response.body) as Map<String, Object?>;
      final rates = json['rates']! as Map<String, Object?>;
      return FxRates(
        date: LocalDate.parse(json['date']! as String),
        perEuro: {
          for (final MapEntry(:key, :value) in rates.entries)
            key: (value! as num).toDouble(),
        },
        fetchedAt: (now ?? DateTime.now()).toUtc(),
      );
    } on Object {
      throw const FxException('The ECB rates came in an unknown format');
    }
  }

  void close() => _client.close();
}
