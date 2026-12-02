import 'dart:typed_data';

import 'package:just_utilities/src/models/cars/cars_backup.dart';
import 'package:just_utilities/src/models/finances/finances_backup.dart';
import 'package:just_utilities/src/models/projects/projects_backup.dart';
import 'package:just_utilities/src/models/rent/rent_backup.dart';
import 'package:just_utilities/src/models/shared/backup_file.dart';
import 'package:just_utilities/src/models/stocks/stocks_backup.dart';
import 'package:just_utilities/src/repositories/cars/cars_repository.dart';
import 'package:just_utilities/src/repositories/finances/finances_repository.dart';
import 'package:just_utilities/src/repositories/projects/projects_repository.dart';
import 'package:just_utilities/src/repositories/rent/rent_repository.dart';
import 'package:just_utilities/src/repositories/stocks/stocks_repository.dart';
import 'package:just_utilities/src/services/backup/backup_codec.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';

/// The stores a backup of a device filled by [seed] carries, as the app
/// exports them: the device is an in-memory database of its own.
Future<Map<String, List<BackupRecord>>> backupStores(
  Future<void> Function(AppDatabase db) seed,
) async {
  final db = await MemoryDatabases().open('other device.db');
  try {
    await seed(db);
    return {
      ...StocksBackup.storesOf(await StocksRepository(db).data()),
      ...FinancesBackup.storesOf(await FinancesRepository(db).data()),
      ...ProjectsBackup.storesOf(await ProjectsRepository(db).data()),
      ...RentBackup.storesOf(await RentRepository(db).data()),
      ...CarsBackup.storesOf(await CarsRepository(db).data()),
    };
  } finally {
    await db.close();
  }
}

/// The file a device filled by [seed] exports, made on 28 Nov 2026. In a
/// widget test, make it inside `tester.runAsync`.
Future<Uint8List> backupFrom(
  Future<void> Function(AppDatabase db) seed,
) async => encodeBackup(
  BackupFile(
    exportedAt: DateTime.utc(2026, 11, 28, 12),
    stores: await backupStores(seed),
  ),
);
