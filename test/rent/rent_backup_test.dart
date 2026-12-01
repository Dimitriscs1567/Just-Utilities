import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/rent/rent.dart';
import 'package:just_utilities/src/models/rent/rent_backup.dart';
import 'package:just_utilities/src/models/rent/rent_chart.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/shared/finance_currency.dart';
import 'package:just_utilities/src/providers/shared/database_provider.dart';
import 'package:just_utilities/src/providers/shared/formats_providers.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/rent/rent_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:just_utilities/src/services/migrations/migrations.dart';

import '../support/rent_seed.dart';

Future<AppDatabase> openDevice(String name) async {
  final db = await MemoryDatabases().open(name);
  addTearDown(db.close);
  return db;
}

/// The laptop: [seedRent] with an overview chart and one on Studio's page.
Future<RentRepository> laptop() async {
  final db = await openDevice('laptop.db');
  await seedRent(
    charts: {
      const RentScope.overview(): [RentChartKind.rentAndPaid],
      const RentScope.rent(2): [RentChartKind.perYear],
    },
  )(db);
  return RentRepository(db);
}

/// [stores] through JSON, as in a file.
Map<String, List<BackupRecord>> throughJson(
  Map<String, List<BackupRecord>> stores,
) => BackupFile.fromJson(
  jsonDecode(
    jsonEncode(
      BackupFile(
        exportedAt: null,
        stores: stores,
      ).toJson(version: schemaVersion),
    ),
  ) as Map<String, Object?>,
).stores;

Future<RentImport> plan(RentRepository from, RentRepository into) async =>
    RentImport.plan(
      RentBackup.fromStores(
        throughJson(RentBackup.storesOf(await from.data())),
      ),
      await into.data(),
    );

/// Whether a payment record is the apartment's 800 € (converted).
bool isEuros(Map<String, Object?> value) =>
    value['rentId'] == 1 && value['currency'] == 'EUR';

/// The Rent stores of a [seedRent] device, with [change] made to the value
/// of the first record of [store] that [which] picks.
Future<Map<String, List<BackupRecord>>> changed(
  String store,
  bool Function(Map<String, Object?> value) which,
  void Function(Map<String, Object?> value) change,
) async {
  final db = await openDevice('other.db');
  await seedRent()(db);
  final stores = throughJson(
    RentBackup.storesOf(await RentRepository(db).data()),
  );
  change(stores[store]!.firstWhere((record) => which(record.value)).value);
  return stores;
}

void main() {
  test('an export holds the Rent stores record for record, as the database '
      'keeps them', () async {
    final db = await openDevice('laptop.db');
    await seedRent(
      charts: {
        const RentScope.rent(1): [RentChartKind.paidPerMonth],
      },
    )(db);
    final stores = RentBackup.storesOf(await RentRepository(db).data());
    for (final name in [
      'rents',
      'rentChanges',
      'rentPayments',
      'rentCharts',
      'rentSettings',
    ]) {
      expect(
        {for (final record in stores[name]!) record.key: record.value},
        {
          for (final record in await db.find(Collection<Object>(name)))
            record.key: record.value,
        },
        reason: name,
      );
    }
    expect(stores['rents']!.first.value, {
      'uuid': isA<String>(),
      'name': 'Apartment',
      'currency': 'SEK',
      'firstMonth': '2026-08',
      'lastMonth': null,
      'amount': 9000.0,
    });
    expect(stores['rentPayments']!.firstWhere((r) => isEuros(r.value)).value, {
      'uuid': isA<String>(),
      'rentId': 1,
      'date': '2026-09-29',
      'amount': 800.0,
      'currency': 'EUR',
      'converted': 9000.0,
      'rate': 11.25,
      'rateDate': '2026-09-29',
    });
    expect(stores['rentPayments']!.first.value['converted'], isNull);
  });

  test(
    'an empty device gets everything, under its own ids, and only once',
    () async {
      final from = await laptop();
      final into = RentRepository(await openDevice('phone.db'));
      // The phone has a rent of its own, so the laptop's get other ids.
      await into.saveRent(rent('Garage', first: '2026-01', amount: 900));

      final first = await plan(from, into);
      expect([for (final r in first.newRents) r.name], ['Apartment', 'Studio']);
      expect(first.newChanges, hasLength(1));
      expect(first.newPayments, hasLength(7));
      expect(first.newCharts, hasLength(2));
      expect(await into.importBackup(first), (
        rents: 2,
        changes: 1,
        payments: 7,
        charts: 2,
      ));

      final data = await into.data();
      expect(
        [for (final r in data.rents) (r.id, r.name)],
        [(1, 'Garage'), (2, 'Apartment'), (3, 'Studio')],
      );
      expect(data.changes.single.rentId, 2);
      expect({for (final p in data.payments) p.rentId}, {2, 3});
      expect(
        data.payments.firstWhere((p) => p.conversion != null).conversion,
        apartmentEuros,
      );
      expect(data.charts.keys, {
        const RentScope.overview(),
        const RentScope.rent(3),
      });
      expect(data.settings!.currency, FinanceCurrency.sek);

      final second = await plan(from, into);
      expect(second.isEmpty, isTrue);
      expect(second.rentsHere, 2);
      expect(second.changesHere, 1);
      expect(second.paymentsHere, 7);
      expect(second.chartsHere, 2);
      expect(await into.importBackup(first), (
        rents: 0,
        changes: 0,
        payments: 0,
        charts: 0,
      ));
    },
  );

  test('a change for a month that has one here, a rent in another currency '
      'here and a kind of chart already shown are left out', () async {
    final from = await laptop();
    final laptopRents = (await from.data()).rents;
    final apartment = laptopRents[0];
    final studio = laptopRents[1];
    final into = RentRepository(await openDevice('phone.db'));
    // Here: the same apartment, which changes in October too; the same
    // studio, in kronor; and rent and paid on the overview.
    final apartmentHere = (await into.saveRent(
      Rent(
        uuid: apartment.uuid,
        name: 'Apartment',
        currency: FinanceCurrency.sek,
        firstMonth: apartment.firstMonth,
        amount: 9000,
      ),
    )).id!;
    await into.saveChange(rentChange(apartmentHere, '2026-10', 9600));
    await into.saveRent(
      Rent(
        uuid: studio.uuid,
        name: 'Studio',
        currency: FinanceCurrency.sek,
        firstMonth: studio.firstMonth,
        lastMonth: studio.lastMonth,
        amount: 4400,
      ),
    );
    await into.saveCharts(const RentScope.overview(), [
      newRentChart(RentChartKind.rentAndPaid),
    ]);

    final next = await plan(from, into);
    expect(next.newRents, isEmpty);
    expect(next.rentsHere, 2);
    expect(next.newChanges, isEmpty);
    expect(
      [
        for (final (change, why) in next.changesLeftOut)
          (change.month.toString(), why),
      ],
      [('2026-10', ChangeLeftOut.monthTaken)],
    );
    expect(next.otherCurrency, {studio.uuid: (changes: 0, payments: 4)});
    expect(next.newPayments, hasLength(3));
    expect(next.chartsLeftOut.single.chart.kind, RentChartKind.rentAndPaid);
    expect(next.newCharts.single.chart.kind, RentChartKind.perYear);
    expect(await into.importBackup(next), (
      rents: 0,
      changes: 0,
      payments: 3,
      charts: 1,
    ));

    final data = await into.data();
    expect({for (final p in data.payments) p.rentId}, {apartmentHere});
    expect(data.changes.single.amount, 9600);
  });

  test("reading is strict: anything the database wouldn't keep makes the "
      'file damaged', () async {
    void damaged(Map<String, List<BackupRecord>> stores) => expect(
      () => RentBackup.fromStores(stores),
      throwsA(isA<BackupException>()),
    );

    // A payment in its rent's currency that says it was converted.
    damaged(
      await changed('rentPayments', (value) => value['rentId'] == 1, (value) {
        value['converted'] = 9000;
        value['rate'] = 1;
        value['rateDate'] = '2026-07-28';
      }),
    );
    // A payment in the other currency without its conversion.
    damaged(
      await changed('rentPayments', isEuros, (value) {
        value['converted'] = null;
        value['rate'] = null;
        value['rateDate'] = null;
      }),
    );
    // A change in its rent's first month.
    damaged(
      await changed('rentChanges', (_) => true, (value) {
        value['month'] = '2026-08';
      }),
    );
    // A rent whose last month is before its first.
    damaged(
      await changed('rents', (value) => value['name'] == 'Studio', (value) {
        value['lastMonth'] = '2026-01';
      }),
    );
    // A payment of a rent the file doesn't have.
    damaged(
      await changed('rentPayments', (_) => true, (value) {
        value['rentId'] = 9;
      }),
    );
    // A rent that isn't above 0.
    damaged(
      await changed('rents', (_) => true, (value) {
        value['amount'] = 0;
      }),
    );
  });

  test(
    'the import dialog says what it adds and what is here already',
    () async {
      final from = await laptop();
      final phone = await openDevice('phone.db');
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(phone),
          numberLocaleProvider.overrideWithValue('en_US'),
        ],
      );
      addTearDown(container.dispose);
      final section = container
          .read(backupSectionsProvider)
          .firstWhere((section) => section.key == 'rent');

      final stores = throughJson(RentBackup.storesOf(await from.data()));
      final first = await section.plan(stores);
      expect(first.adds, [
        '2 rents: Apartment, Studio',
        '1 rent change, Oct 2026',
        '7 payments, Jul 2026 – Nov 2026',
        "2 charts: Rent and paid on the overview, Per year on Studio's page",
      ]);
      expect(first.alreadyHere, isEmpty);
      expect(first.leftOut, isEmpty);
      expect(await first.apply(), [
        '2 rents',
        '1 rent change',
        '7 payments',
        '2 charts',
      ]);

      final again = await section.plan(stores);
      expect(again.isEmpty, isTrue);
      expect(again.alreadyHere, [
        '2 rents',
        '1 rent change',
        '7 payments',
        '2 charts',
      ]);
    },
  );
}
