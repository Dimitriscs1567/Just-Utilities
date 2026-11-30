import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/utility.dart';
import '../../repositories/shared/home_repository.dart';
import 'database_provider.dart';
import 'utilities_providers.dart';

final homeRepositoryProvider = Provider<HomeRepository>(
  (ref) => HomeRepository(ref.watch(databaseProvider)),
);

/// The utilities on home, in their order, each with its [Utility.order],
/// saved in the database. Home starts empty; the user adds utilities, moves
/// them and removes them (which deletes what they keep).
final homeUtilitiesProvider = NotifierProvider<HomeUtilities, List<Utility>>(
  HomeUtilities.new,
);

class HomeUtilities extends Notifier<List<Utility>> {
  @override
  List<Utility> build() =>
      ref.read(homeRepositoryProvider).loadNow(ref.read(utilitiesProvider));

  /// Puts [added] at the end of home, in their order; those already there
  /// stay where they are.
  Future<void> add(Iterable<Utility> added) async {
    final next = [...state];
    for (final utility in added) {
      if (!next.contains(utility)) next.add(utility);
    }
    if (next.length != state.length) await _save(next);
  }

  /// [add]s the utilities named by [ids], skipping ones this version
  /// doesn't have.
  Future<void> addIds(Iterable<String> ids) => add([
    for (final utility in ref.read(utilitiesProvider))
      if (ids.contains(utility.id)) utility,
  ]);

  /// Moves [utility] [by] places: −1 left, 1 right.
  Future<void> move(Utility utility, int by) async {
    final from = state.indexOf(utility);
    final to = from + by;
    if (from < 0 || to < 0 || to >= state.length) return;
    final next = [...state]
      ..removeAt(from)
      ..insert(to, utility);
    await _save(next);
  }

  /// What [utility] keeps on this device, for the dialog that asks before
  /// [remove].
  Future<List<String>> summaryOf(Utility utility) => utility.summary(ref);

  /// Deletes everything [utility] keeps on this device, then takes it off
  /// home.
  Future<void> remove(Utility utility) async {
    await utility.deleteData(ref);
    if (!ref.mounted) return;
    await _save([
      for (final other in state)
        if (other != utility) other,
    ]);
  }

  /// Saves [utilities] as home, each at its place in the list.
  Future<void> _save(List<Utility> utilities) async {
    state = [
      for (final (order, utility) in utilities.indexed)
        utility.copyWith(order: order),
    ];
    await ref.read(homeRepositoryProvider).save(state);
  }
}
