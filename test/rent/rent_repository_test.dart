import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/rent/rent_chart.dart';
import 'package:just_utilities/src/models/rent/rent_settings.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/repositories/rent/rent_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';

import '../support/rent_seed.dart';

Future<AppDatabase> openDevice() async {
  final db = await MemoryDatabases().open('device.db');
  addTearDown(db.close);
  return db;
}

void main() {
  test('everything is read back: changes by month, payments by date, a '
      'conversion with its payment', () async {
    final db = await openDevice();
    await seedRent(
      charts: {
        const RentScope.overview(): [RentChartKind.rentAndPaid],
        const RentScope.rent(2): [RentChartKind.perYear],
      },
    )(db);
    final data = await RentRepository(db).data();
    expect(
      [for (final r in data.rents) (r.id, r.name)],
      [(1, 'Apartment'), (2, 'Studio')],
    );
    expect(data.rents.last.lastMonth.toString(), '2027-02');
    expect(data.rents.first.lastMonth, isNull);
    expect(
      [for (final c in data.changes) (c.month.toString(), c.amount)],
      [('2026-10', 9500)],
    );
    expect([
      for (final p in data.payments) p.date.toString(),
    ], orderedEquals([...data.payments.map((p) => p.date.toString())]..sort()));
    final euros = data.payments.firstWhere(
      (payment) =>
          payment.currency == FinanceCurrency.eur && payment.rentId == 1,
    );
    expect(euros.conversion, apartmentEuros);
    expect(euros.inRent, 9000);
    expect(data.charts.keys, {
      const RentScope.overview(),
      const RentScope.rent(2),
    });
    expect(data.settings, const RentSettings(currency: FinanceCurrency.sek));
  });

  test('deleting a rent deletes its changes, payments and charts, so a new '
      'rent given its id starts empty', () async {
    final db = await openDevice();
    await seedRent(
      charts: {
        const RentScope.rent(1): [RentChartKind.paidPerMonth],
        const RentScope.rent(2): [RentChartKind.paidPerMonth],
      },
    )(db);
    final repository = RentRepository(db);

    await repository.deleteRent(1);

    final data = await repository.data();
    expect([for (final r in data.rents) r.name], ['Studio']);
    expect(data.changes, isEmpty);
    expect({for (final p in data.payments) p.rentId}, {2});
    expect(data.charts.keys, {const RentScope.rent(2)});
  });

  test('deleteAll empties every Rent store', () async {
    final db = await openDevice();
    await seedRent(
      charts: {
        const RentScope.overview(): [RentChartKind.rentPerMonth],
      },
    )(db);
    final repository = RentRepository(db);

    await repository.deleteAll();

    final data = await repository.data();
    expect(data.rents, isEmpty);
    expect(data.changes, isEmpty);
    expect(data.payments, isEmpty);
    expect(data.charts, isEmpty);
    expect(data.settings, isNull);
  });
}
