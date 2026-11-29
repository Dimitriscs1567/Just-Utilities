/// A trimmed, non-empty string with single spaces (Yahoo's short names pad
/// with runs of them: "Vanguard S&P 500 UCITS ETF    R"), or null.
String? singleSpaced(Object? value) {
  if (value is! String) return null;
  final cleaned = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  return cleaned.isEmpty ? null : cleaned;
}
