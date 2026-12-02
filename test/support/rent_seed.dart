import 'package:just_utilities/src/models/rent/rent.dart';
import 'package:just_utilities/src/models/rent/rent_change.dart';
import 'package:just_utilities/src/models/rent/rent_chart.dart';
import 'package:just_utilities/src/models/rent/rent_payment.dart';
import 'package:just_utilities/src/models/rent/rent_settings.dart';
import 'package:just_utilities/src/models/shared/ecb_conversion.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/models/shared/year_month.dart';
import 'package:just_utilities/src/repositories/rent/rent_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/utils/ids.dart';

// Made-up rents and figures; the user's own stay out of the repository.

Rent rent(
  String name, {
  FinanceCurrency currency = FinanceCurrency.sek,
  required String first,
  String? last,
  required double amount,
}) => Rent(
  uuid: newUuid(),
  name: name,
  currency: currency,
  firstMonth: YearMonth.parse(first),
  lastMonth: last == null ? null : YearMonth.parse(last),
  amount: amount,
);

RentChange rentChange(int rentId, String month, double amount) => RentChange(
  uuid: newUuid(),
  rentId: rentId,
  month: YearMonth.parse(month),
  amount: amount,
);

RentPayment rentPayment(
  int rentId,
  String date,
  double amount, {
  FinanceCurrency currency = FinanceCurrency.sek,
  EcbConversion? conversion,
}) => RentPayment(
  uuid: newUuid(),
  rentId: rentId,
  date: LocalDate.parse(date),
  amount: amount,
  currency: currency,
  conversion: conversion,
);

/// The 800 € paid for the apartment on 29 Sep 2026: 9,000 kr at 11.25.
final apartmentEuros = EcbConversion(
  amount: 9000,
  rate: 11.25,
  date: LocalDate.parse('2026-09-29'),
);

/// Stores, in a new database (so the ids below are theirs):
///
/// - Apartment (SEK, rent 1): 9,000 kr a month from Aug 2026, 9,500 kr
///   from Oct 2026 (change 1), no last month; payments of 9,000 kr (28 Jul
///   2026, before its first month), 9,000 kr (30 Aug 2026) and 800 € (29
///   Sep 2026, saved as 9,000 kr at 11.25 kr a euro): payments 1–3. By 28
///   Nov 2026 Aug–Nov are due, 37,000 kr; 27,000 kr is paid, so Aug and
///   Sep are paid in full, Oct has 500 kr left and Nov 9,500 kr: 10,000 kr
///   unpaid.
/// - with [studio], Studio (EUR, rent 2): 400 € a month from Sep 2026 to
///   Feb 2027; four payments of 400 € (1 Sep, 1 Oct, 1 Nov and 20 Nov
///   2026): Sep–Nov are paid, and 400 € is paid ahead.
///
/// Then [charts] on their screens, and the totals' currency when given.
Future<void> Function(AppDatabase db) seedRent({
  bool studio = true,
  Map<RentScope, List<RentChartKind>> charts = const {},
  FinanceCurrency? currency = FinanceCurrency.sek,
}) => (db) async {
  final repository = RentRepository(db);
  final apartment = (await repository.saveRent(
    rent('Apartment', first: '2026-08', amount: 9000),
  )).id!;
  await repository.saveChange(rentChange(apartment, '2026-10', 9500));
  await repository.savePayment(rentPayment(apartment, '2026-07-28', 9000));
  await repository.savePayment(rentPayment(apartment, '2026-08-30', 9000));
  await repository.savePayment(
    rentPayment(
      apartment,
      '2026-09-29',
      800,
      currency: FinanceCurrency.eur,
      conversion: apartmentEuros,
    ),
  );
  if (studio) {
    final id = (await repository.saveRent(
      rent(
        'Studio',
        currency: FinanceCurrency.eur,
        first: '2026-09',
        last: '2027-02',
        amount: 400,
      ),
    )).id!;
    for (final date in [
      '2026-09-01',
      '2026-10-01',
      '2026-11-01',
      '2026-11-20',
    ]) {
      await repository.savePayment(
        rentPayment(id, date, 400, currency: FinanceCurrency.eur),
      );
    }
  }
  for (final MapEntry(key: scope, value: kinds) in charts.entries) {
    await repository.saveCharts(scope, [
      for (final kind in kinds) newRentChart(kind),
    ]);
  }
  if (currency != null) {
    await repository.saveSettings(RentSettings(currency: currency));
  }
};
