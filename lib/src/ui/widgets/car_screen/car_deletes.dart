import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/cars/car_km.dart';
import '../../../models/cars/cars_math.dart';
import '../../../models/cars/tyre_fitting.dart';
import '../../../models/cars/tyre_set.dart';
import '../../../providers/cars/car_actions.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import '../shared/confirm_dialog.dart';

/// "Summer 940 km · winter 450 km": a month's km by the tyres that did
/// them ("other tyres" for tyres not added here).
String sharesLine(Formats formats, List<TyreShare> shares) {
  final line = [
    for (final share in shares)
      '${share.tyre?.kind.label ?? 'other tyres'} ${formats.km(share.km)}',
  ].join(' · ');
  return line.isEmpty ? line : line[0].toUpperCase() + line.substring(1);
}

/// Asks, then deletes [work]'s car with its kilometers, tyres and
/// fittings; true when it did. Once the user agrees, [leave] goes away from
/// the car's pages first.
Future<bool> deleteCar(
  BuildContext context,
  WidgetRef ref,
  CarWork work, {
  VoidCallback? leave,
}) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(carActionsProvider);
  final parts = [
    if (work.km.isNotEmpty)
      formats.count(work.km.length, 'month of km', 'months of km'),
    if (work.tyres.isNotEmpty)
      formats.count(work.tyres.length, 'tyre set', 'tyre sets'),
    if (work.fittings.isNotEmpty)
      formats.count(work.fittings.length, 'fitting', 'fittings'),
  ];
  final confirmed = await confirmDelete(
    context,
    title: 'Delete ${work.car.name}?',
    message: parts.isEmpty
        ? 'It has no kilometers or tyres.'
        : 'This deletes its ${joinWithAnd(parts)} from this device. It '
              "can't be undone.",
  );
  if (confirmed) {
    leave?.call();
    await actions.deleteCar(work.car);
  }
  return confirmed;
}

/// Asks, then deletes [entry], a month of km; true when it did.
Future<bool> deleteKm(BuildContext context, WidgetRef ref, CarKm entry) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(carActionsProvider);
  final confirmed = await confirmDelete(
    context,
    title: 'Delete this month?',
    message: '${formats.longMonth(entry.month)} · ${formats.km(entry.km)}',
  );
  if (confirmed) await actions.deleteKm(entry);
  return confirmed;
}

/// Asks, then deletes [tyre] of [work]'s car with its fittings; true when
/// it did.
Future<bool> deleteTyre(
  BuildContext context,
  WidgetRef ref,
  TyreSet tyre,
  CarWork work,
) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(carActionsProvider);
  final fittings = work.fittingsOf(tyre).length;
  final confirmed = await confirmDelete(
    context,
    title: 'Delete ${tyre.name}?',
    message: fittings == 0
        ? "They haven't been fitted. They're deleted from this device; it "
              "can't be undone."
        : 'This deletes their '
              '${formats.count(fittings, 'fitting', 'fittings')} too, from '
              'this device: the tyres on before each one stay on until the '
              "next fitting. It can't be undone.",
  );
  if (confirmed) await actions.deleteTyre(tyre);
  return confirmed;
}

/// Asks, then deletes [fitting] of [work]'s car; true when it did. The
/// question says which tyres stay on then.
Future<bool> deleteFitting(
  BuildContext context,
  WidgetRef ref,
  TyreFitting fitting,
  CarWork work,
) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(carActionsProvider);
  final tyre = work.tyreOf(fitting.tyreId);
  final before = work.before(fitting);
  final confirmed = await confirmDelete(
    context,
    title: 'Delete this fitting?',
    message:
        '${formats.date(fitting.date)} · ${tyre?.name ?? 'Tyres'} on. '
        '${before == null ? 'Until the next fitting, no tyres are known on the car.' : 'The ${before.name} stay on until the next fitting.'}',
  );
  if (confirmed) await actions.deleteFitting(fitting);
  return confirmed;
}
