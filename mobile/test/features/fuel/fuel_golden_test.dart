import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';

import '../../support/fs_test_support.dart';

/// Golden images of the Fuel tab at 390x844.
///
/// NOT APPROVED. Built ahead on open records: they record what the screen
/// looks like, not what it should look like. Compared on Windows only, as
/// the other golden images are.
///
/// To redraw them:
/// `flutter test --update-goldens test/features/fuel/fuel_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  for (final (name, themeMode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    for (final goal in <int?>[null, 100]) {
      final file = goal == null ? 'fuel_$name' : 'fuel_goal_$name';
      testWidgets('Fuel, ${goal == null ? 'no goal' : 'a goal'}, $name', (
        tester,
      ) async {
        final store = testStore();
        const day = LocalDate(2026, 11, 12);
        await store.fuel.changeWater(store.ownerId, day, 56);
        await store.fuel.setWaterGoal(store.ownerId, goal);
        await store.fuel.setFasting(store.ownerId, day, goal != null);
        await pumpApp(
          tester,
          store: store,
          themeMode: themeMode,
          clock: TestClock(DateTime(2026, 11, 12, 7, 30)),
        );
        await openTab(tester, 'Fuel');
        await loadHeroPhoto(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/$file.png'),
        );
      }, skip: !Platform.isWindows);
    }
  }
}
