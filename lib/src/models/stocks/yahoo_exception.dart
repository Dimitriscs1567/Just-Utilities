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
