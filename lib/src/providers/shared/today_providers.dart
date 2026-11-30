import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shared/local_date.dart';

/// The device's clock; tests replace it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's date for everything that depends on it: charts, projections,
/// yearly earnings and the forms' default dates. It moves on when the date
/// changes: it looks at the clock every minute, and when the app comes back
/// to the foreground (a phone can keep an app in the background for days).
/// Tests fix it with an override.
final todayProvider = Provider<LocalDate>((ref) {
  final now = ref.watch(clockProvider);
  final today = LocalDate.fromDateTime(now());
  void check() {
    if (LocalDate.fromDateTime(now()) != today) ref.invalidateSelf();
  }

  final timer = Timer.periodic(const Duration(minutes: 1), (_) => check());
  final lifecycle = AppLifecycleListener(onResume: check);
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
  });
  return today;
});
