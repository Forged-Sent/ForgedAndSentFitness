import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_card_catalog_provider.dart';

import '../../support/fs_test_support.dart';

final _card = find.byKey(const ValueKey('fs-view-workout-card'));
final _image = find.byKey(const ValueKey('fs-card-image'));

Future<TestWorkoutRepository> _finish(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.dark,
  bool fail = false,
}) async {
  final app = await pumpApp(
    tester,
    themeMode: mode,
    clock: TestClock(liftingEvening),
  );
  await openTodaysWorkout(tester);
  await startWorkout(tester);
  expect(_card, findsNothing);
  for (final (set, weight) in <(int, String)>[
    (0, '135'),
    (1, '140'),
    (2, '145'),
  ]) {
    await typeNumber(tester, repsField(0, set), '5');
    await typeNumber(tester, weightField(0, set), weight);
  }
  await typeNumber(tester, repsField(1, 0), '8');
  await typeNumber(tester, weightField(1, 0), '50');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  app.clock.time = liftingEvening.add(const Duration(minutes: 42));
  (app.store.workouts as TestWorkoutRepository).failHistoryReads = fail;
  await showOnWorkoutPage(tester, finishWorkoutButton);
  await tester.tap(finishWorkoutButton);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('fs-finish-anyway')));
  await tester.pumpAndSettle();
  await showOnWorkoutPage(tester, _card);
  final container = ProviderScope.containerOf(
    tester.element(_card),
    listen: false,
  );
  await tester.runAsync(
    () => container.read(workoutCardCatalogProvider.future),
  );
  await tester.tap(_card.hitTestable());
  await tester.pumpAndSettle();
  return app.store.workouts as TestWorkoutRepository;
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets(
    'a finished workout opens a labelled image and closes to its locked summary',
    (tester) async {
      await _finish(tester);
      expect(_image, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.bySemanticsLabel(RegExp('5 reps × 135 lb')),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('2500 lb moved')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('42:00 elapsed')), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(_image, findsNothing);
      expect(_card.hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'a failed history cannot leave a card with missing PRs, retry loads it',
    (tester) async {
      final workouts = await _finish(tester, fail: true);
      expect(find.text('Could not load the workout card.'), findsOneWidget);
      expect(_image, findsNothing);
      workouts.failHistoryReads = false;
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('TRY AGAIN'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_image, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_image, findsNothing);
      expect(_card.hitTestable(), findsOneWidget);
    },
  );

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('the card, ${mode.name}', (tester) async {
      await _finish(tester, mode: mode);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/workout_card_${mode.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }
}
