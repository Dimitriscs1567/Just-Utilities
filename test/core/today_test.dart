import 'dart:ui' show AppLifecycleState;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/models/shared/local_date.dart';
import 'package:just_utilities/src/providers/shared/today_providers.dart';

/// Tells the app its lifecycle changed, as the platform does (the binding
/// goes through the states in between).
Future<void> setLifecycle(WidgetTester tester, AppLifecycleState state) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.lifecycle.name,
      const StringCodec().encodeMessage(state.toString()),
      (_) {},
    );

void main() {
  // The containers are made inside the tests, so their timers run on the
  // tests' fake clock, and disposed before the end, which checks that no
  // timer is left.
  testWidgets('today moves on at midnight in an app left open', (tester) async {
    var now = DateTime(2026, 11, 28, 23, 58, 30);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    try {
      expect(container.read(todayProvider), const LocalDate(2026, 11, 28));

      now = DateTime(2026, 11, 28, 23, 59, 30);
      await tester.pump(const Duration(minutes: 1));
      expect(container.read(todayProvider), const LocalDate(2026, 11, 28));

      now = DateTime(2026, 11, 29, 0, 0, 30);
      await tester.pump(const Duration(minutes: 1));
      expect(container.read(todayProvider), const LocalDate(2026, 11, 29));
    } finally {
      container.dispose();
    }
  });

  testWidgets('today moves on when the app comes back from the background', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 28, 22);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    try {
      expect(container.read(todayProvider), const LocalDate(2026, 11, 28));

      await setLifecycle(tester, AppLifecycleState.paused);
      now = DateTime(2026, 12, 1, 8);
      expect(container.read(todayProvider), const LocalDate(2026, 11, 28));
      await setLifecycle(tester, AppLifecycleState.resumed);

      expect(container.read(todayProvider), const LocalDate(2026, 12, 1));
    } finally {
      container.dispose();
    }
  });
}
