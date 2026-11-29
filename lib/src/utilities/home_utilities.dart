import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/preferences.dart';
import 'utility.dart';

/// The utilities on home, in their order, saved in the preferences. Home
/// starts empty; the user adds utilities, moves them and removes them
/// (which deletes what they keep).
final homeUtilitiesProvider = NotifierProvider<HomeUtilities, List<Utility>>(
  HomeUtilities.new,
);

class HomeUtilities extends Notifier<List<Utility>> {
  @override
  List<Utility> build() => [
    for (final id in ref.read(appPreferencesProvider).home) ?_byId(id),
  ];

  /// The utility named [id]; null for one this version doesn't have.
  Utility? _byId(String id) => ref
      .read(utilitiesProvider)
      .where((utility) => utility.id == id)
      .firstOrNull;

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
  Future<void> addIds(Iterable<String> ids) =>
      add([for (final id in ids) ?_byId(id)]);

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

  Future<void> _save(List<Utility> utilities) async {
    state = utilities;
    await ref.read(appPreferencesProvider).setHome([
      for (final utility in utilities) utility.id,
    ]);
  }
}
