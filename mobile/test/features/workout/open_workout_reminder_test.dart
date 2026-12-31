import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/open_workout_reminders.dart';
import 'package:forged_and_sent/src/alerts/rest_alerts.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/features/workout/application/open_workout_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/workout/application/rest_alert_keeper.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:go_router/go_router.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show AskedOfAWeek, newSession;

class _Phone implements OpenWorkoutReminders {
  bool permitted = true;
  bool launchedByAlarm = false;
  bool refuseNextAlarm = false;
  final alarms = <OpenWorkoutAlarm, DateTime>{};
  final sent = <DateTime>[];
  final responses = StreamController<void>.broadcast();

  @override
  bool get supported => true;

  @override
  Future<bool> allowed() async => permitted;

  @override
  Future<Set<OpenWorkoutAlarm>> held() async => alarms.keys.toSet();

  @override
  Future<void> schedule(
    OpenWorkoutAlarm alarm, {
    required DateTime atUtc,
  }) async {
    if (refuseNextAlarm) {
      refuseNextAlarm = false;
      throw StateError('Alarm refused');
    }
    alarms[alarm] = atUtc;
    sent.add(atUtc);
  }

  @override
  Future<void> cancel(OpenWorkoutAlarm alarm) async {
    alarms.remove(alarm);
  }

  @override
  Stream<void> get taps => responses.stream;

  @override
  Future<bool> startedTheApp() async => launchedByAlarm;
}

class _RestPrompt extends FakeRestAlerts {
  final response = Completer<bool>();

  @override
  Future<bool> ask() async {
    permitted = await response.future;
    return permitted;
  }
}

final Finder _trainCard = find.byKey(
  const ValueKey<String>('fs-train-carried-over'),
);

Future<WorkoutSession> _seed(LocalStore store, String id, DateTime startedAt) =>
    store.workouts.seedSession(newSession(id, startedAt, owner: store.ownerId));

void main() {
  setUpAll(loadAppFonts);

  late _Phone phone;
  late LocalStore store;
  late TestClock clock;

  setUp(() {
    phone = _Phone();
    store = testStore();
    clock = TestClock(liftingEvening);
    addTearDown(phone.responses.close);
  });

  ProviderContainer container(FakeRestAlerts rest) {
    final providers = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(clock),
        restAlertsProvider.overrideWithValue(rest),
        openWorkoutRemindersProvider.overrideWithValue(phone),
        eventIdProvider.overrideWithValue(() => eid('added')),
      ],
    );
    addTearDown(providers.dispose);
    return providers;
  }

  Future<WorkoutViewModel> model(
    ProviderContainer providers,
    WorkoutSession session,
  ) async {
    final provider = workoutViewModelProvider(
      WorkoutKey(session.day, session.id),
    );
    providers.listen(provider, (_, _) {});
    await providers.read(provider.future);
    return providers.read(provider.notifier);
  }

  DateTime due() => clock.time.toUtc().add(const Duration(hours: 2));

  test(
    'a shared devotional prompt marker cannot arm a reminder without a rest',
    () async {
      final session = await _seed(store, 'monday', clock.time);
      final rest = FakeRestAlerts(permitted: false);
      phone.permitted = false;
      final providers = container(rest);
      final alarms = providers.read(openWorkoutReminderKeeperProvider);
      final restKeeper = providers.read(restAlertKeeperProvider);
      final workout = await model(providers, session);
      final exercise = session.exercises.first;
      final set = exercise.sets.first;

      // The devotional permission flow uses this same denial marker.
      await store.settings.markRestAlertAsked();
      await restKeeper.sync();
      expect(await workout.setReps(set.id, 4), isTrue);
      await alarms.settled();
      expect(phone.alarms, isEmpty);
      expect(await store.settings.restAlertAllowedAfterStart(), isFalse);

      // Another part of the app gaining OS permission still proves no rest.
      rest.permitted = true;
      phone.permitted = true;
      await restKeeper.sync();
      expect(await workout.setTicked(set.id, ticked: true), isTrue);
      await alarms.settled();
      expect(phone.alarms, isEmpty);

      // The next actual rest start can use the existing OS permission.
      clock.time = clock.time.add(const Duration(minutes: 3));
      expect(await workout.startRest(exercise), isTrue);
      await restKeeper.settled();
      await alarms.settled();
      expect(await store.settings.restAlertAllowedAfterStart(), isTrue);
      expect(phone.alarms.values.single, due());
    },
  );

  for (final paused in <bool>[false, true]) {
    test(
      'upgrade confirms an owned legacy ${paused ? 'paused' : 'started'} rest '
      'only with current permission',
      () async {
        final session = await _seed(store, 'legacy', clock.time);
        final exercise = session.exercises.first;
        await store.settings.markRestAlertAsked();
        await store.workouts.setRest(
          exercise.id,
          baseSeconds: 120,
          endsAtUtc: paused
              ? null
              : clock.time.toUtc().add(const Duration(minutes: 2)),
          pausedSeconds: paused ? 65 : null,
        );
        final providers = container(FakeRestAlerts(permitted: false));
        final alarms = providers.read(openWorkoutReminderKeeperProvider);
        final workout = await model(providers, session);
        final set = exercise.sets.first;

        phone.permitted = false;
        await alarms.reconcile(store);
        await workout.setReps(set.id, 4);
        await alarms.settled();
        expect(phone.sent, isEmpty);
        expect(await store.settings.restAlertAllowedAfterStart(), isFalse);

        phone.permitted = true;
        await alarms.reconcile(store);
        expect(phone.sent, isEmpty);
        expect(await store.settings.restAlertAllowedAfterStart(), isTrue);
        // The positive proof was retained even after the timer gets reset.
        await store.workouts.setRest(exercise.id, baseSeconds: 120);
        await workout.setReps(set.id, 5);
        await alarms.settled();
        expect(phone.alarms.values.single, due());
      },
    );
  }

  test('upgrade does not treat another owner’s rest as evidence', () async {
    final session = await _seed(store, 'owned', clock.time);
    final other = await store.workouts.seedSession(
      newSession('other', clock.time, owner: 'other-owner'),
    );
    await store.workouts.setRest(
      other.exercises.first.id,
      baseSeconds: 120,
      pausedSeconds: 65,
    );
    await store.settings.markRestAlertAsked();
    final providers = container(FakeRestAlerts(permitted: true));
    final alarms = providers.read(openWorkoutReminderKeeperProvider);
    final workout = await model(providers, session);
    await alarms.reconcile(store);
    await workout.setReps(session.exercises.first.sets.first.id, 5);
    await alarms.settled();
    expect(phone.alarms, isEmpty);
    expect(await store.settings.restAlertAllowedAfterStart(), isFalse);
  });

  test(
    'committed sets and rests reset one alarm; no-ops and failed saves do not',
    () async {
      final session = await _seed(store, 'monday', clock.time);
      final rest = FakeRestAlerts(permitted: true);
      final providers = container(rest);
      final alarms = providers.read(openWorkoutReminderKeeperProvider);
      final workout = await model(providers, session);
      final exercise = session.exercises.first;
      final set = exercise.sets.first;
      final repository = store.workouts as TestWorkoutRepository;

      expect(await workout.startRest(exercise), isTrue);
      await providers.read(restAlertKeeperProvider).settled();
      await alarms.settled();
      final id = phone.alarms.keys.single;
      expect(phone.alarms[id], due());

      clock.time = clock.time.add(const Duration(minutes: 20));
      repository.hold();
      final save = workout.setReps(set.id, 5);
      await alarms.settled();
      expect(phone.sent, hasLength(1));
      clock.time = clock.time.add(const Duration(minutes: 2));
      repository.release();
      expect(await save, isTrue);
      await alarms.settled();
      expect(phone.alarms, <OpenWorkoutAlarm, DateTime>{id: due()});

      clock.time = clock.time.add(const Duration(minutes: 10));
      expect(await workout.setReps(set.id, 5), isTrue);
      repository.failSets = true;
      expect(await workout.setWeight(set.id, 135), isFalse);
      await alarms.settled();
      expect(phone.sent, hasLength(2));

      repository.failSets = false;
      expect(await workout.setWeight(set.id, 135), isTrue);
      await alarms.settled();
      expect(phone.alarms[id], due());
      clock.time = clock.time.add(const Duration(minutes: 2));
      expect(await workout.setTicked(set.id, ticked: true), isTrue);
      await alarms.settled();
      expect(phone.alarms[id], due());
      clock.time = clock.time.add(const Duration(minutes: 2));
      expect(await workout.adjustRest(exercise, 15), isTrue);
      await alarms.settled();
      expect(phone.alarms[id], due());
      clock.time = clock.time.add(const Duration(minutes: 2));
      expect(await workout.addSet(exercise), isTrue);
      await alarms.settled();
      expect(phone.alarms[id], due());

      expect(await workout.finish(session.id), isTrue);
      await alarms.settled();
      expect(phone.alarms, isEmpty);
    },
  );

  test(
    'the first rest prompt can stay open while a newer edit commits',
    () async {
      final session = await _seed(store, 'monday', clock.time);
      final rest = _RestPrompt();
      phone.permitted = false;
      final providers = container(rest);
      final alarms = providers.read(openWorkoutReminderKeeperProvider);
      final workout = await model(providers, session);
      final exercise = session.exercises.first;

      expect(await workout.startRest(exercise), isTrue);
      clock.time = clock.time.add(const Duration(minutes: 3));
      expect(await workout.setReps(exercise.sets.first.id, 6), isTrue);
      await alarms.settled();
      expect(phone.alarms, isEmpty);
      phone.permitted = true;
      rest.response.complete(true);
      await providers.read(restAlertKeeperProvider).settled();
      await alarms.settled();
      expect(phone.alarms.values.single, due());
    },
  );

  test('SQLite upgrade carries rest confirmation across relaunch', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fs-open-reminder-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final original = await openLocalStoreIn(directory, background: false);
    try {
      await original.settings.markRestAlertAsked();
      final session = await _seed(original, 'legacy-disk', clock.time);
      await original.workouts.setRest(
        session.exercises.first.id,
        baseSeconds: 120,
        pausedSeconds: 30,
      );
      expect(await original.settings.restAlertAllowedAfterStart(), isFalse);
    } finally {
      await original.close();
    }
    final upgraded = await openLocalStoreIn(directory, background: false);
    try {
      final keeper = OpenWorkoutReminderKeeper(
        reminders: phone,
        currentStore: () => upgraded,
        clock: clock,
        clockAhead: () => Duration.zero,
      );
      await keeper.reconcile(upgraded);
      expect(await upgraded.settings.restAlertAllowedAfterStart(), isTrue);
      expect(phone.sent, isEmpty);
    } finally {
      await upgraded.close();
    }
    final reopened = await openLocalStoreIn(directory, background: false);
    try {
      expect(await reopened.settings.restAlertAllowedAfterStart(), isTrue);
      expect(await reopened.settings.restAlertAsked(), isTrue);
    } finally {
      await reopened.close();
    }
  });

  test(
    'workouts have independent alarms; launch only removes obsolete ones',
    () async {
      final monday = await _seed(store, 'monday', clock.time);
      final tuesday = await _seed(
        store,
        'tuesday',
        clock.time.add(const Duration(days: 1)),
      );
      await store.settings.markRestAlertAllowedAfterStart();
      LocalStore currentStore = store;
      OpenWorkoutReminderKeeper newKeeper() => OpenWorkoutReminderKeeper(
        reminders: phone,
        currentStore: () => currentStore,
        clock: clock,
        clockAhead: () => Duration.zero,
      );
      final first = newKeeper();
      await first.activity(store, monday.id, clock.time);
      await first.activity(store, tuesday.id, clock.time);
      expect(phone.alarms.keys.map((alarm) => alarm.id).toSet(), hasLength(2));

      final restarted = newKeeper();
      clock.time = clock.time.add(const Duration(hours: 4));
      await restarted.reconcile(store);
      expect(phone.sent, hasLength(2));
      await restarted.cancel(store.ownerId, monday.id);
      expect(
        phone.alarms.keys.single.key,
        openWorkoutAlarmKey(store.ownerId, tuesday.id),
      );
      await restarted.activity(
        store,
        monday.id,
        clock.time.subtract(const Duration(hours: 3)),
      );
      expect(phone.sent, hasLength(2));

      phone.permitted = false;
      await restarted.reconcile(store);
      expect(phone.alarms, isEmpty);
      phone.permitted = true;
      await restarted.reconcile(store);
      expect(phone.sent, hasLength(2));

      await restarted.activity(store, tuesday.id, clock.time);
      expect(phone.alarms, hasLength(1));
      phone.refuseNextAlarm = true;
      await restarted.activity(store, tuesday.id, clock.time);
      expect(phone.alarms, isEmpty);
      await restarted.activity(store, tuesday.id, clock.time);
      expect(phone.alarms, hasLength(1));
      currentStore = LocalStore.inMemory(ownerId: 'different-owner');
      await restarted.reconcile(currentStore);
      expect(phone.alarms, isEmpty);
      await restarted.activity(store, tuesday.id, clock.time);
      expect(phone.alarms, isEmpty);
    },
  );

  for (final finish in <bool>[false, true]) {
    testWidgets(
      'cold tap opens Train and ${finish ? 'Finish now' : 'Discard'} cancels the alarm',
      (tester) async {
        final session = (await tester.runAsync(() async {
          final seeded = await _seed(store, 'monday', liftingEvening);
          await store.settings.markRestAlertAllowedAfterStart();
          return seeded;
        }))!;
        phone.launchedByAlarm = true;
        phone.alarms[(
          id: -64,
          key: openWorkoutAlarmKey(store.ownerId, session.id),
        )] = referenceTime
            .toUtc();
        await pumpApp(
          tester,
          store: store,
          clock: TestClock(referenceTime),
          workoutReminders: phone,
        );
        expect(find.byType(TrainPage), findsOneWidget);
        expect(_trainCard, findsOneWidget);
        expect(phone.alarms, hasLength(1));

        await tapVisible(
          tester,
          find.byKey(
            ValueKey<String>(
              finish ? 'fs-train-finish-now' : 'fs-train-discard',
            ),
          ),
        );
        await tapVisible(
          tester,
          find.byKey(
            ValueKey<String>(
              finish ? 'fs-finish-anyway' : 'fs-discard-confirm',
            ),
          ),
        );
        expect(phone.alarms, isEmpty);
        final held = await tester.runAsync(
          () => store.workouts.readSessionById(session.id),
        );
        if (finish) {
          expect(held?.finished, isTrue);
        } else {
          expect(held, isNull);
        }
      },
    );
  }

  testWidgets('a warm tap brings the Train journal draft back intact', (
    tester,
  ) async {
    final session = (await tester.runAsync(() async {
      final seeded = await _seed(store, 'monday', liftingEvening);
      await store.workouts.finishSession(seeded.id, liftingEvening);
      return seeded;
    }))!;
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Train');
    GoRouter.of(
      tester.element(find.byType(TrainPage)),
    ).go(ShellDestinations.sessionPath(session.day, session.id));
    await tester.pumpAndSettle();
    final write = find.byKey(const ValueKey<String>('fs-workout-write-about'));
    await showOnWorkoutPage(tester, write);
    await tapVisible(tester, write);
    await tester.enterText(entryBox, 'Only in this draft');
    await openTab(tester, 'Today');
    expect(entryBox, findsNothing);

    phone.responses.add(null);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'Only in this draft',
    );
  });
}
