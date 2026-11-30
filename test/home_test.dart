import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/utility.dart';
import 'package:just_utilities/src/providers/shared/utilities_providers.dart';
import 'package:just_utilities/src/repositories/shared/home_repository.dart';
import 'package:just_utilities/src/services/database/app_database.dart';
import 'package:just_utilities/src/services/database/memory_databases.dart';
import 'package:material_ui/material_ui.dart';

/// A made-up second utility, so home has an order to keep.
final notes = Utility(
  id: 'notes',
  name: 'Notes',
  description: 'Quick notes',
  icon: Icons.notes,
  path: '/notes',
  summary: (ref) async => const [],
  deleteData: (ref) async {},
);

final stocks = utilities.firstWhere((utility) => utility.id == 'stocks');

void main() {
  test('a utility on home is the record {"order": n} under its id', () {
    final placed = Utility.fromJson('stocks', {'order': 3}, utilities)!;

    expect(placed, stocks);
    expect(placed.order, 3);
    expect(placed.name, 'Stocks');
    expect(placed.toJson(), {'order': 3});
    expect(stocks.order, isNull, reason: "the list's utility isn't placed");
    expect(Utility.fromJson('weather', {'order': 0}, utilities), isNull);
  });

  test('home is saved and read back in its order', () async {
    final db = await MemoryDatabases().open();
    addTearDown(db.close);
    final home = HomeRepository(db);
    final all = [...utilities, notes];

    await home.save([stocks.copyWith(order: 0), notes.copyWith(order: 1)]);
    await home.save([notes.copyWith(order: 0), stocks.copyWith(order: 1)]);

    final records = await db.find(const Collection<String>('home'));
    expect(
      {for (final r in records) r.key: r.value},
      {
        'notes': {'order': 0},
        'stocks': {'order': 1},
      },
    );
    for (final loaded in [await home.load(all), home.loadNow(all)]) {
      expect(
        [for (final u in loaded) (u.id, u.order)],
        [('notes', 0), ('stocks', 1)],
      );
    }
    expect(
      [for (final u in await home.load(utilities)) u.id],
      ['stocks'],
      reason: "a utility this version doesn't have is skipped",
    );
  });
}
