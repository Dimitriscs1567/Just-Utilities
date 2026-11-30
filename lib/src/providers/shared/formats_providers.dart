import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/formatting.dart';

/// The locale whose number formats the app uses: the device's region
/// (`el_GR` writes 8.955,06 €, `en_US` €8,955.06). Dates are English.
final numberLocaleProvider = Provider<String>((ref) {
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  final country = locale.countryCode;
  final tag = country == null || country.isEmpty
      ? locale.languageCode
      : '${locale.languageCode}_$country';
  return Intl.verifiedLocale(
    tag,
    NumberFormat.localeExists,
    onFailure: (_) => 'en_US',
  )!;
});

final formatsProvider = Provider<Formats>(
  (ref) => Formats(ref.watch(numberLocaleProvider)),
);
