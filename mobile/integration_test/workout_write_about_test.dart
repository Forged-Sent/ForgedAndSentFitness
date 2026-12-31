import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'journal_restart_support.dart' show fieldIn, showForTap;
import 'workout_restart_support.dart';

/// Device test for "Write about this workout": on a real device, with the
/// phone's own keyboard and the app's own database file, a finished
/// workout's button opens an entry whose question names the workout; saved,
/// it is one more entry in his journal and the workout is as it was.
///
///     flutter test integration_test/workout_write_about_test.dart -d <device>
///
/// It runs on the next lifting day, like the workout restart test, and
/// **starts with the app not installed**.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const words = 'Device test entry. The last set was a fight.';

  testWidgets('a finished workout is written about on the device', (
    tester,
  ) async {
    final clock = await startAppOnLiftingDay(tester);
    await openTodaysWorkout(tester);
    expect(
      await storedSession(tester, clock),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'from the emulator and run the test again.',
    );
    await bringIntoView(tester, startWorkoutButton);
    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();
    await bringIntoView(tester, prayerAmenButton);
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, workoutClock);
    await typeNumber(tester, repsField(0, 0), '5');
    await typeNumber(tester, weightField(0, 0), '135');
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    await bringIntoView(tester, anyway);
    await tester.tap(anyway);
    await tester.pumpAndSettle();
    final before = (await storedSession(tester, clock))!;
    expect(before.finished, isTrue);

    final write = find.byKey(const ValueKey<String>('fs-workout-write-about'));
    await showOnWorkoutPage(tester, write);
    await tester.tap(write);
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsOneWidget);
    final question = AboutWorkout(
      day: before.day,
      title: before.title,
    ).question;
    expect(find.text(question), findsOneWidget);

    await tester.enterText(fieldIn('fs-entry-box'), words);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey<String>('fs-entry-save'));
    await showForTap(tester, save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final wrote = find.byKey(const ValueKey<String>('fs-workout-wrote-about'));
    await pumpUntilFound(tester, find.byType(WorkoutPage));
    await showOnWorkoutPage(tester, wrote);
    expect(wrote, findsOneWidget);
    expect(find.textContaining(words), findsNothing);

    // One entry with those words in the database file, and the workout is
    // the same one, finished when it was, with the same reps and weights.
    // Its other fields are compared in `write_about_workout_test.dart`.
    final store = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(localStoreProvider);
    final entries = (await store.journal.watchEntries(store.ownerId).first)
        .where((entry) => entry.text == words)
        .toList();
    expect(entries, hasLength(1));
    expect(entries.single.source, JournalSource.workout);
    expect(entries.single.prompt, question);
    final after = (await storedSession(tester, clock))!;
    expect(after.id, before.id);
    expect(after.finishedAtUtc, before.finishedAtUtc);
    expect(
      <(int?, double?)>[
        for (final exercise in after.exercises)
          for (final set in exercise.sets) (set.reps, set.weightLb),
      ],
      <(int?, double?)>[
        for (final exercise in before.exercises)
          for (final set in exercise.sets) (set.reps, set.weightLb),
      ],
    );
    debugPrint('DEVICE TEST: an entry about the workout was saved.');
  });
}
