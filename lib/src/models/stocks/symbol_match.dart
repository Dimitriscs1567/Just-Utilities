import '../../utils/text.dart';
import 'yahoo_exception.dart';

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
          singleSpaced(json['longname']) ??
          singleSpaced(json['shortname']) ??
          symbol,
      exchange:
          singleSpaced(json['exchDisp']) ??
          singleSpaced(json['exchange']) ??
          '',
      kind: singleSpaced(json['quoteType']) ?? '',
      type:
          singleSpaced(json['typeDisp']) ??
          singleSpaced(json['quoteType']) ??
          '',
    );
  }
}
