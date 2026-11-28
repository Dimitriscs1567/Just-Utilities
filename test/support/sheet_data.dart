import 'package:just_utilities/src/core/local_date.dart';
import 'package:just_utilities/src/utilities/stocks/domain/purchase.dart';

/// The 18 VUAA purchases of the user's Stocks.xlsx: date, amount (€) and the
/// shares the broker gave.
const sheetRows = <(String, double, double)>[
  ('2025-06-30', 100, 0.98775187),
  ('2025-07-25', 355.53, 3.42944287),
  ('2025-08-25', 223.42, 2.11472041),
  ('2025-09-26', 450, 4.13486268),
  ('2025-10-24', 456.79, 4.08968861),
  ('2025-11-25', 451.33, 4.04853251),
  ('2025-12-29', 461.19, 4.07656542),
  ('2026-01-23', 470.05, 4.14762564),
  ('2026-02-25', 467.39, 4.16340367),
  ('2026-03-23', 450, 4.18245932),
  ('2026-04-24', 450, 3.83256298),
  ('2026-05-25', 460.64, 3.68556521),
  ('2026-06-29', 539.23, 4.28640699),
  ('2026-07-24', 721.16, 5.70899303),
  ('2026-08-25', 539.34, 4.2405944),
  ('2026-09-25', 529.24, 4.04046264),
  ('2026-10-26', 536.34, 4.06041335),
  ('2026-11-25', 530.92, 4.19981805),
];

/// The uuid of the sheet's purchase [index] (from 0) of stock [stockId]:
/// the same in every test, and never the same for two stocks.
String sheetUuid(int stockId, int index) =>
    '5ee70000-0000-4000-8000-'
    '${stockId.toString().padLeft(4, '0')}'
    '${(index + 1).toString().padLeft(8, '0')}';

List<Purchase> sheetPurchases(int stockId) => [
  for (final (index, (date, amount, shares)) in sheetRows.indexed)
    Purchase(
      uuid: sheetUuid(stockId, index),
      stockId: stockId,
      date: LocalDate.parse(date),
      amount: amount,
      shares: shares,
    ),
];
