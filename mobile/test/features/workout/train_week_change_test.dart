import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/data/memory_journal_repository.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/memory_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_view_model.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';

import '../../support/fs_test_support.dart';

/// S4a slice 4: Train reads a day's workouts, and those before and after
/// its week, through providers keyed by date. Once the week on Train is
/// another, the old week's are let go, so an app left open for weeks does
/// not keep listening to the store for every week it has shown.
void main() {
  test('when the week on Train changes, the lists of the week before are '
      'let go', () async {
    final clock = TestClock(liftingEvening);
    final days = MemoryDayRepository();
    final store = LocalStore(
      ownerId: 'local-test',
      days: days,
      journal: MemoryJournalRepository(),
      settings: MemorySettingsRepository(),
      workouts: MemoryWorkoutRepository(days),
      close: () async {},
    );
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(clock),
        workoutLibraryProvider.overrideWith(
          (ref) async => loadBundledWorkoutLibrary(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(trainViewModelProvider, (_, _) {});
    await container.read(trainViewModelProvider.future);

    final monday = LocalDate.of(liftingEvening);
    final wednesday = monday.addDays(2);
    expect(monday.weekday, DateTime.monday);
    expect(container.read(sessionsBeforeProvider(monday).exists), isTrue);
    expect(container.read(sessionsOnDayProvider(wednesday).exists), isTrue);

    // A week later, the app still open.
    clock.time = liftingEvening.add(const Duration(days: 7));
    container.read(todayDateProvider.notifier).refresh();
    await container.read(trainViewModelProvider.future);
    await container.pump();

    expect(
      container.read(sessionsBeforeProvider(monday.addDays(7)).exists),
      isTrue,
    );
    expect(container.read(sessionsBeforeProvider(monday).exists), isFalse);
    expect(
      container.read(sessionsAfterProvider(monday.addDays(6)).exists),
      isFalse,
    );
    expect(container.read(sessionsOnDayProvider(wednesday).exists), isFalse);
  });
}
