import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/data/memory_journal_repository.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/memory_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/exercise_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show newSession;

const LocalDate _monday = LocalDate(2026, 11, 9);

/// A store whose writes of a set wait until the test lets them through,
/// as a slow disk would.
class _SlowWorkouts extends MemoryWorkoutRepository {
  _SlowWorkouts(super.days);

  Completer<void>? gate;

  /// The values written, in the order they reached the store.
  final List<Object?> written = <Object?>[];

  @override
  Future<void> setReps(String setId, int? reps) async {
    await gate?.future;
    written.add(reps);
    return super.setReps(setId, reps);
  }

  @override
  Future<void> setWeight(String setId, double? weightLb) async {
    await gate?.future;
    written.add(weightLb);
    return super.setWeight(setId, weightLb);
  }
}

/// A store whose new orders of the exercises wait, one by one, until the
/// test lets each through, as a slow disk would.
class _SlowOrders extends MemoryWorkoutRepository {
  _SlowOrders(super.days);

  /// One for each new order asked for, in the order they reached the store.
  final List<Completer<void>> gates = <Completer<void>>[];

  /// When true, the store takes no new order.
  bool refuse = false;

  /// While set, what the store holds reaches the screens late.
  Completer<void>? late;

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      super.watchSession(ownerId, day).asyncMap((WorkoutSession? held) async {
        await late?.future;
        return held;
      });

  @override
  Future<bool> reorderExercises(
    String sessionId,
    List<String> exerciseIds,
  ) async {
    final gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    if (refuse) return false;
    return super.reorderExercises(sessionId, exerciseIds);
  }
}

/// A store whose workouts cannot be read.
class _NoWorkouts extends MemoryWorkoutRepository {
  _NoWorkouts(super.days);

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      Stream<WorkoutSession?>.error(StateError('It cannot be read.'));
}

/// A store whose plan can be read until the test says it is lost. The
/// sessions it holds can still be read after that.
class _PlanLost extends MemoryWorkoutRepository {
  _PlanLost(super.days);

  bool lost = false;

  @override
  Stream<WorkoutPlan?> watchPlan(String ownerId) => lost
      ? Stream<WorkoutPlan?>.error(StateError('The plan cannot be read.'))
      : super.watchPlan(ownerId);

  @override
  Future<WorkoutPlan> ensurePlan(
    String ownerId,
    WorkoutPlan Function() create,
  ) => lost
      ? Future<WorkoutPlan>.error(StateError('The plan cannot be read.'))
      : super.ensurePlan(ownerId, create);
}

class _SecondRestFails extends MemoryWorkoutRepository {
  _SecondRestFails(super.days);
  int attempts = 0;

  @override
  Future<void> setRest(
    String exerciseId, {
    required int baseSeconds,
    DateTime? endsAtUtc,
    int? pausedSeconds,
  }) async {
    if (++attempts == 2) throw StateError('Second write refused');
    return super.setRest(
      exerciseId,
      baseSeconds: baseSeconds,
      endsAtUtc: endsAtUtc,
      pausedSeconds: pausedSeconds,
    );
  }
}

void main() {
  setUpAll(loadAppFonts);

  test(
    'after the second timer write fails, another tap counts from the saved one',
    () async {
      final days = MemoryDayRepository();
      final workouts = _SecondRestFails(days);
      final session = await workouts.startSession(
        newSession('rest', liftingEvening),
      );
      final store = LocalStore(
        ownerId: session.ownerId,
        days: days,
        journal: MemoryJournalRepository(),
        settings: MemorySettingsRepository(),
        workouts: workouts,
        close: () async {},
      );
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
        ],
      );
      addTearDown(container.dispose);
      final provider = workoutViewModelProvider(WorkoutKey(session.day));
      container.listen(provider, (_, _) {});
      final lift = (await container.read(
        provider.future,
      )).session!.exercises.first;
      final model = container.read(provider.notifier);
      final first = model.adjustRest(lift, 15);
      final second = model.adjustRest(lift, 15);
      expect(await first, isTrue);
      expect(await second, isFalse);
      // Reuse the row that the three taps were made on, before the redraw.
      expect(await model.adjustRest(lift, 15), isTrue);
      final stored = await workouts.readSessionById(session.id);
      expect(
        stored!.exercises.first.restBaseSeconds,
        lift.restBaseSeconds + 30,
      );
    },
  );

  test('a started workout opens and takes a set when neither the plan nor '
      'the program can be read: it is drawn from the session alone', () async {
    final days = MemoryDayRepository();
    final workouts = _PlanLost(days);
    final store = LocalStore(
      ownerId: 'local-test',
      days: days,
      journal: MemoryJournalRepository(),
      settings: MemorySettingsRepository(),
      workouts: workouts,
      close: () async {},
    );
    var issued = 0;
    ProviderContainer open({required bool programReadable}) {
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          eventIdProvider.overrideWithValue(() => eid('id${++issued}')),
          workoutLibraryProvider.overrideWith(
            (ref) async => programReadable
                ? loadBundledWorkoutLibrary()
                : throw StateError('The program cannot be read.'),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    final provider = workoutViewModelProvider(const WorkoutKey(_monday));

    // He starts Monday's workout while everything can be read.
    final first = open(programReadable: true);
    first.listen(provider, (_, _) {});
    final before = await first.read(provider.future);
    expect(before.session, isNull);
    expect(before.planDay, isNotNull);
    expect(before.planned, hasLength(7));
    expect(before.canStart, isTrue);
    expect(
      await first.read(provider.notifier).start(before.seen!),
      StartOutcome.started,
    );

    // The app is opened again. Now the plan and the program both fail.
    workouts.lost = true;
    final second = open(programReadable: false);
    second.listen(provider, (_, _) {});
    final view = await second.read(provider.future);

    // The workout is there, whole, from what the session holds.
    final session = view.session!;
    expect(session.exercises, hasLength(7));
    expect(session.superset, <int>[5, 6]);
    expect(view.supersetLabels, <String?>[
      null,
      null,
      null,
      null,
      null,
      'A1',
      'A2',
    ]);
    expect(view.live, isTrue);
    expect(view.canStart, isFalse);
    // Nothing of the plan was asked for.
    expect(view.planDay, isNull);
    expect(view.planned, isEmpty);

    // And it can be logged: the set reaches the store and the page's view.
    final setId = session.exercises.first.sets.first.id;
    final model = second.read(provider.notifier);
    expect(await model.setReps(setId, 5), isTrue);
    final stored = (await model.storedSession())!;
    expect(stored.exercises.first.sets.first.reps, 5);
    await pumpEventQueue();
    final redrawn = await second.read(provider.future);
    expect(redrawn.session!.exercises.first.sets.first.reps, 5);
  });

  test('start answers "failed" when the week cannot be read while the '
      'program is still loading, and leaves no error unheard', () async {
    final days = MemoryDayRepository();
    final loading = Completer<WorkoutLibrary>();
    final container = ProviderContainer(
      // Answered at the first failure, not after several more tries.
      retry: (_, _) => null,
      overrides: [
        localStoreProvider.overrideWithValue(
          LocalStore(
            ownerId: 'local-test',
            days: days,
            journal: MemoryJournalRepository(),
            settings: MemorySettingsRepository(),
            workouts: _NoWorkouts(days),
            close: () async {},
          ),
        ),
        clockProvider.overrideWithValue(TestClock(liftingEvening)),
        eventIdProvider.overrideWithValue(() => eid('id')),
        workoutLibraryProvider.overrideWith((ref) => loading.future),
      ],
    );
    addTearDown(container.dispose);
    final provider = workoutViewModelProvider(const WorkoutKey(_monday));
    container.listen(provider, (_, _) {});
    // As the page has them once it has shown the day.
    for (var i = 0; i < 7; i++) {
      container.listen(sessionForDayProvider(_monday.addDays(i)), (_, _) {});
    }
    final model = container.read(provider.notifier);

    final starting = model.start(
      WeekSeen(
        WorkoutPlan.startingFor(_monday),
        null,
        started: const <LocalDate, String>{},
      ),
    );
    // The week's workouts have failed by now; the program is still loading.
    await pumpEventQueue();
    loading.complete(await loadBundledWorkoutLibrary());

    expect(await starting, StartOutcome.failed);
    await pumpEventQueue();
  });

  test('the page keeps the order he asked for last until its own write is '
      'stored, whatever the store holds on the way (record '
      '2026-12-05-reorder-exercises)', () async {
    final days = MemoryDayRepository();
    final workouts = _SlowOrders(days);
    var issued = 0;
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(
          LocalStore(
            ownerId: 'local-test',
            days: days,
            journal: MemoryJournalRepository(),
            settings: MemorySettingsRepository(),
            workouts: workouts,
            close: () async {},
          ),
        ),
        clockProvider.overrideWithValue(TestClock(liftingEvening)),
        eventIdProvider.overrideWithValue(() => 'id${++issued}'),
        workoutLibraryProvider.overrideWith(
          (ref) async => loadBundledWorkoutLibrary(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final provider = workoutViewModelProvider(const WorkoutKey(_monday));
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final model = container.read(provider.notifier);
    expect(
      await model.start(container.read(provider).value!.seen!),
      StartOutcome.started,
    );
    await pumpEventQueue();

    Future<bool> move(int from, int to) {
      final session = container.read(provider).value!.session!;
      return container
          .read(provider.notifier)
          .moveBlock(session, exerciseBlocks(session)[from].first.id, to);
    }

    List<String> shown() => <String>[
      for (final e in container.read(provider).value!.session!.exercises)
        e.name,
    ];
    Future<List<String>> stored() async => <String>[
      for (final e in (await workouts.readSession(
        'local-test',
        _monday,
      ))!.exercises)
        e.name,
    ];
    final original = shown();
    expect(original, hasLength(7));
    final swapped = <String>[original[1], original[0], ...original.skip(2)];

    // He moves the squat down, and at once back up: the original order.
    final first = move(0, 1);
    final second = move(1, 0);
    await pumpEventQueue();
    expect(shown(), original);

    // Another change reaches the store, which still holds the original
    // order, while both moves wait.
    final squat = container.read(provider).value!.session!.exercises.first;
    await workouts.setRest(squat.id, baseSeconds: 100);
    await pumpEventQueue();
    expect(shown(), original);

    // The first move is stored: for a moment the store holds the swap.
    workouts.gates[0].complete();
    await pumpEventQueue();
    expect(await stored(), swapped);
    expect(shown(), original, reason: 'the swap he took back never shows');

    // The second is stored too.
    expect(workouts.gates, hasLength(2));
    workouts.gates[1].complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    await pumpEventQueue();
    expect(await stored(), original);
    expect(shown(), original);

    // The same when the page hears of both only after both are stored: the
    // swap he took back never shows, and a move he makes meanwhile starts
    // from what he sees.
    final late = workouts.late = Completer<void>();
    final third = move(0, 1);
    final fourth = move(1, 0);
    await pumpEventQueue();
    workouts.gates[2].complete();
    await pumpEventQueue();
    workouts.gates[3].complete();
    expect(await third && await fourth, isTrue);
    final seen = <List<String>>[];
    container.listen(provider, (_, _) => seen.add(shown()));
    workouts.late = null;
    late.complete();
    await pumpEventQueue();
    expect(seen, isNotEmpty);
    expect(seen, everyElement(original));
    expect(shown(), original);
  });

  test('a page opened again while a move is on its way, or has just been '
      'stored, shows that order and moves from it; one the store refuses is '
      'a failure', () async {
    final days = MemoryDayRepository();
    final workouts = _SlowOrders(days);
    var issued = 0;
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(
          LocalStore(
            ownerId: 'local-test',
            days: days,
            journal: MemoryJournalRepository(),
            settings: MemorySettingsRepository(),
            workouts: workouts,
            close: () async {},
          ),
        ),
        clockProvider.overrideWithValue(TestClock(liftingEvening)),
        eventIdProvider.overrideWithValue(() => 'id${++issued}'),
        workoutLibraryProvider.overrideWith(
          (ref) async => loadBundledWorkoutLibrary(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final provider = workoutViewModelProvider(const WorkoutKey(_monday));
    // Train keeps listening to the day's session behind the page.
    container.listen(sessionForDayProvider(_monday), (_, _) {});
    var page = container.listen(provider, (_, _) {});
    await container.read(provider.future);
    await container
        .read(provider.notifier)
        .start(container.read(provider).value!.seen!);
    await pumpEventQueue();
    Future<bool> move(int from, int to) {
      final session = container.read(provider).value!.session!;
      return container
          .read(provider.notifier)
          .moveBlock(session, exerciseBlocks(session)[from].first.id, to);
    }

    List<String> shown() => <String>[
      for (final e in container.read(provider).value!.session!.exercises)
        e.name,
    ];
    final original = shown();
    final late = workouts.late = Completer<void>();
    final first = move(0, 1);

    Future<void> reopen() async {
      final before = container.read(provider.notifier);
      page.close();
      await container.pump();
      await pumpEventQueue();
      expect(container.read(provider.exists), isFalse);
      page = container.listen(provider, (_, _) {});
      await container.read(provider.future);
      expect(container.read(provider.notifier), isNot(same(before)));
    }

    // While it is on its way.
    await reopen();
    expect(shown().take(2), <String>[original[1], original[0]]);
    workouts.gates[0].complete();
    expect(await first, isTrue);
    // And once it is stored, before the page has heard of it.
    await reopen();
    expect(shown().take(2), <String>[original[1], original[0]]);

    final second = move(1, 2);
    await pumpEventQueue();
    workouts.gates[1].complete();
    expect(await second, isTrue);
    workouts.late = null;
    late.complete();
    await pumpEventQueue();
    final moved = <String>[
      original[1],
      original[2],
      original[0],
      ...original.skip(3),
    ];
    expect(shown(), moved);

    // Finished meanwhile: the store refuses, and that is a failure he is
    // told of.
    final session = container.read(provider).value!.session!;
    final third = move(0, 1);
    await pumpEventQueue();
    workouts.refuse = true;
    workouts.gates[2].complete();
    expect(await third, isFalse);
    expect(container.read(workoutWritesProvider).failed(session.id), <String>{
      orderChange,
    });
    await pumpEventQueue();
    expect(shown(), moved);
  });

  group('every change is on its way to the store at once, and a pause '
      'waits for the last of them', () {
    late _SlowWorkouts workouts;
    late ProviderContainer container;
    late ProviderSubscription<AsyncValue<WorkoutView>> watching;
    late WorkoutViewModel model;
    late String setId;
    late String secondSetId;

    setUp(() async {
      final days = MemoryDayRepository();
      workouts = _SlowWorkouts(days);
      var issued = 0;
      container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(
            LocalStore(
              ownerId: 'local-test',
              days: days,
              journal: MemoryJournalRepository(),
              settings: MemorySettingsRepository(),
              workouts: workouts,
              close: () async {},
            ),
          ),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          eventIdProvider.overrideWithValue(() => eid('id${++issued}')),
          workoutLibraryProvider.overrideWith(
            (ref) async => loadBundledWorkoutLibrary(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final provider = workoutViewModelProvider(const WorkoutKey(_monday));
      // Keeps the view model alive for the test.
      watching = container.listen(provider, (_, _) {});
      await container.read(provider.future);
      model = container.read(provider.notifier);
      expect(
        await model.start(container.read(provider).value!.seen!),
        StartOutcome.started,
      );
      final session = (await workouts
          .watchSession('local-test', _monday)
          .first)!;
      setId = session.exercises.first.sets.first.id;
      secondSetId = session.exercises.first.sets[1].id;
      // The view model has the started session too, as the page would
      // before it offers Finish.
      for (var i = 0; i < 50; i++) {
        if (container.read(provider).value?.session != null) break;
        await pumpEventQueue();
      }
      expect(container.read(provider).value?.session?.id, session.id);
    });

    Future<({int? reps, double? weight})> stored() async {
      final session = (await workouts
          .watchSession('local-test', _monday)
          .first)!;
      final set = session.exercises.first.sets.first;
      return (reps: set.reps, weight: set.weightLb);
    }

    test(
      'flush does not return while a change is still being written',
      () async {
        workouts.gate = Completer<void>();
        final reps = model.setReps(setId, 5);
        final weight = model.setWeight(setId, 135);
        var flushed = false;
        final flush = model.flush().then((_) => flushed = true);

        await pumpEventQueue();
        expect(flushed, isFalse);
        expect((await stored()).reps, isNull);

        workouts.gate!.complete();
        await flush;

        expect(flushed, isTrue);
        expect(await reps, isTrue);
        expect(await weight, isTrue);
        expect(await stored(), (reps: 5, weight: 135.0));
      },
    );

    test('changes reach the store in the order they were made', () async {
      workouts.gate = Completer<void>();
      for (final reps in <int>[1, 12, 125, 12, 1]) {
        unawaited(model.setReps(setId, reps));
      }
      unawaited(model.setReps(setId, null));
      unawaited(model.setReps(setId, 8));

      workouts.gate!.complete();
      await model.flush();

      expect(workouts.written, <Object?>[1, 12, 125, 12, 1, null, 8]);
      expect((await stored()).reps, 8);
    });

    test('leaving the page while changes are still on their way loses '
        'none of them', () async {
      // A slow disk: the first write is held, and four more queue up
      // behind it.
      workouts.gate = Completer<void>();
      final writes = <Future<bool>>[
        model.setReps(setId, 5),
        model.setWeight(setId, 135),
        model.setReps(secondSetId, 4),
        model.setWeight(secondSetId, 137.5),
        model.setTicked(setId, ticked: true),
      ];

      // He leaves the workout page: nothing watches the view model any
      // more, so it is disposed, with the writes still queued.
      watching.close();
      await container.pump();
      await pumpEventQueue();
      expect(
        container.read(
          workoutViewModelProvider(const WorkoutKey(_monday)).exists,
        ),
        isFalse,
      );

      // The disk catches up.
      workouts.gate!.complete();
      final results = await Future.wait(writes);

      expect(results, everyElement(isTrue));
      final session = (await workouts
          .watchSession('local-test', _monday)
          .first)!;
      final sets = session.exercises.first.sets;
      expect(
        (sets[0].reps, sets[0].weightLb, sets[0].ticked),
        (5, 135.0, true),
      );
      expect((sets[1].reps, sets[1].weightLb), (4, 137.5));
    });

    test('finishing while leaving the page still finishes, at the time of '
        'the tap', () async {
      workouts.gate = Completer<void>();
      final typed = model.setReps(setId, 5);
      final clock = container.read(clockProvider) as TestClock;
      final finishing = model.finish();
      // The clock moves on while the finish waits its turn.
      clock.time = liftingEvening.add(const Duration(minutes: 30));

      watching.close();
      await container.pump();
      await pumpEventQueue();
      expect(
        container.read(
          workoutViewModelProvider(const WorkoutKey(_monday)).exists,
        ),
        isFalse,
      );
      workouts.gate!.complete();

      expect(await typed, isTrue);
      expect(await finishing, isTrue);
      final session = (await workouts
          .watchSession('local-test', _monday)
          .first)!;
      expect(session.finished, isTrue);
      expect(session.finishedAtUtc, liftingEvening.toUtc());
      expect(session.exercises.first.sets.first.reps, 5);
    });

    // He leaves the workout page, so its view model is disposed, and opens
    // it again: a new view model for the same session.
    Future<WorkoutViewModel> leaveAndReopen() async {
      final provider = workoutViewModelProvider(const WorkoutKey(_monday));
      watching.close();
      await container.pump();
      await pumpEventQueue();
      expect(container.read(provider.exists), isFalse);

      watching = container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final reopened = container.read(provider.notifier);
      expect(identical(reopened, model), isFalse);
      expect(container.read(provider).value?.session, isNotNull);
      return reopened;
    }

    test('a change made after leaving and reopening the page is stored '
        'after the changes still waiting from before', () async {
      // A slow disk: the first write is held and the second waits behind
      // it.
      workouts.gate = Completer<void>();
      final before = <Future<bool>>[
        model.setReps(setId, 5),
        model.setReps(setId, 6),
      ];

      final reopened = await leaveAndReopen();
      final after = reopened.setReps(setId, 7);
      await pumpEventQueue();
      expect(workouts.written, isEmpty);

      workouts.gate!.complete();
      expect(await Future.wait(before), everyElement(isTrue));
      expect(await after, isTrue);

      expect(workouts.written, <Object?>[5, 6, 7]);
      expect((await stored()).reps, 7);
    });

    test('Finish on the reopened page waits for the changes still waiting '
        'from before, and what is checked first has them', () async {
      workouts.gate = Completer<void>();
      final typed = model.setReps(setId, 5);

      final reopened = await leaveAndReopen();
      WorkoutSession? checked;
      final checking = reopened.storedSession().then((s) => checked = s);
      final finishing = reopened.finish();
      await pumpEventQueue();
      // Neither has gone ahead of the change that is still waiting.
      expect(checked, isNull);
      expect(
        (await workouts.watchSession('local-test', _monday).first)!.finished,
        isFalse,
      );

      workouts.gate!.complete();
      expect(await typed, isTrue);
      await checking;
      expect(await finishing, isTrue);

      expect(checked!.exercises.first.sets.first.reps, 5);
      final session = (await workouts
          .watchSession('local-test', _monday)
          .first)!;
      expect(session.finished, isTrue);
      expect(session.exercises.first.sets.first.reps, 5);
    });

    test('a pause on the reopened page waits for the changes still waiting '
        'from before', () async {
      workouts.gate = Completer<void>();
      final typed = model.setReps(setId, 5);

      final reopened = await leaveAndReopen();
      var flushed = false;
      final flush = reopened.flush().then((_) => flushed = true);
      await pumpEventQueue();
      expect(flushed, isFalse);

      workouts.gate!.complete();
      await flush;
      expect(await typed, isTrue);
      expect((await stored()).reps, 5);
    });

    test('a finish asked for one workout never finishes another: "Finish '
        'now" names the workout it was tapped for', () async {
      final finishing = model.finish('another-workout');

      expect(await finishing, isFalse);
      final session = (await workouts
          .watchSession('local-test', _monday)
          .first)!;
      expect(session.finished, isFalse);

      // Named for the workout the page holds, it finishes.
      expect(await model.finish(session.id), isTrue);
      expect(
        (await workouts.watchSession('local-test', _monday).first)!.finished,
        isTrue,
      );
    });

    test('a session keeps its queue only while a change is waiting', () async {
      final writes = container.read(workoutWritesProvider);
      expect(writes.waiting, 0);

      workouts.gate = Completer<void>();
      final typed = model.setReps(setId, 5);
      final again = model.setReps(setId, 6);
      expect(writes.waiting, 1);

      workouts.gate!.complete();
      await typed;
      await again;
      await pumpEventQueue();
      expect(writes.waiting, 0);
    });

    test('with nothing on its way, flush returns at once', () async {
      await model.setReps(setId, 5);

      await model.flush().timeout(const Duration(seconds: 1));

      expect((await stored()).reps, 5);
    });
  });

  testWidgets('when the app is paused the workout page asks for a flush', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await typeNumber(tester, repsField(0, 0), '5');
    final model = ProviderScope.containerOf(
      tester.element(find.byType(WorkoutPage)),
    ).read(workoutViewModelProvider(const WorkoutKey(_monday)).notifier);
    expect(model.flushes, 0);

    // What Android sends when he presses Home or the screen locks.
    for (final state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();

    expect(model.flushes, greaterThanOrEqualTo(1));

    for (final state in <AppLifecycleState>[
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  });

  group('finish by id finishes only a workout of this page', () {
    late MemoryWorkoutRepository workouts;
    late ProviderContainer container;

    WorkoutSession stored(String id, DateTime start, String owner) {
      final made = newSession(id, start, owner: owner);
      return WorkoutSession(
        id: id,
        ownerId: owner,
        day: LocalDate.of(start),
        program: made.program,
        planDay: made.planDay,
        planWeek: made.planWeek,
        title: made.title,
        sessionType: made.sessionType,
        minutes: made.minutes,
        startedAtUtc: start.toUtc(),
        startUtcOffset: start.timeZoneOffset,
        finishEventId: eid('$id-finish'),
        exercises: made.exercises,
      );
    }

    setUp(() async {
      final days = MemoryDayRepository();
      workouts = _SlowWorkouts(days);
      final store = LocalStore(
        ownerId: 'local-test',
        days: days,
        journal: MemoryJournalRepository(),
        settings: MemorySettingsRepository(),
        workouts: workouts,
        close: () async {},
      );
      container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          workoutLibraryProvider.overrideWith(
            (ref) async => loadBundledWorkoutLibrary(),
          ),
        ],
      );
      addTearDown(container.dispose);
      await workouts.storeOtherWorkout(
        stored('his', DateTime(2026, 11, 9, 6), 'local-test'),
      );
      await workouts.storeOtherWorkout(
        stored('other-man', DateTime(2026, 11, 9, 7), 'someone-else'),
      );
      await workouts.storeOtherWorkout(
        stored('other-day', DateTime(2026, 11, 10, 6), 'local-test'),
      );
    });

    Future<bool> finish(WorkoutKey key, String id) async {
      final provider = workoutViewModelProvider(key);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      return container.read(provider.notifier).finish(id);
    }

    test('another man\'s workout, or one of another day, is not finished '
        'and the answer is false', () async {
      expect(await finish(const WorkoutKey(_monday), 'other-man'), isFalse);
      expect(await finish(const WorkoutKey(_monday), 'other-day'), isFalse);
      expect((await workouts.readSessionById('other-man'))!.finished, isFalse);
      expect((await workouts.readSessionById('other-day'))!.finished, isFalse);
    });

    test('on a page opened by one id, another of the same day is not '
        'finished', () async {
      await workouts.storeOtherWorkout(
        stored('his-later', DateTime(2026, 11, 9, 8), 'local-test'),
      );
      expect(
        await finish(const WorkoutKey(_monday, 'his'), 'his-later'),
        isFalse,
      );
      expect((await workouts.readSessionById('his-later'))!.finished, isFalse);
    });

    test('a finish by id still locks the workout if he leaves the page '
        'while the sets before it are being stored', () async {
      final slow = workouts as _SlowWorkouts;
      const key = WorkoutKey(_monday, 'his');
      final provider = workoutViewModelProvider(key);
      final watching = container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final model = container.read(provider.notifier);
      final setId = (await workouts.readSessionById(
        'his',
      ))!.exercises.first.sets.first.id;

      // A slow disk holds a set; he taps Finish, then leaves the page.
      slow.gate = Completer<void>();
      unawaited(model.setReps(setId, 5));
      final finishing = model.finish('his');
      watching.close();
      await container.pump();
      expect(container.read(provider.exists), isFalse);

      slow.gate!.complete();
      expect(await finishing, isTrue);
      expect((await workouts.readSessionById('his'))!.finished, isTrue);
    });

    test('his own workout of the page\'s day is finished', () async {
      expect(await finish(const WorkoutKey(_monday, 'his'), 'his'), isTrue);
      expect((await workouts.readSessionById('his'))!.finished, isTrue);
    });
  });
}
