import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/open_workout_reminders.dart';
import 'package:forged_and_sent/src/alerts/rest_alerts.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/design/fs_page_bar.dart';
import 'package:forged_and_sent/src/features/workout/application/open_workout_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/workout/application/rest_alert_keeper.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_swap.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';
import 'package:go_router/go_router.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession;

class _Phone implements OpenWorkoutReminders {
  bool permitted = true;
  String? launchedByAlarm;
  bool refuseNextAlarm = false;
  Completer<void>? heldGate;
  Completer<void>? heldEntered;
  final alarms = <OpenWorkoutAlarm, DateTime>{};
  final sent = <DateTime>[];
  final responses = StreamController<String>.broadcast();

  @override
  bool get supported => true;

  @override
  Future<bool> allowed() async => permitted;

  @override
  Future<Set<OpenWorkoutAlarm>> held() async {
    heldEntered?.complete();
    await heldGate?.future;
    return alarms.keys.toSet();
  }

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
  Stream<String> get taps => responses.stream;

  @override
  Future<String?> startedTheApp() async => launchedByAlarm;
}

class _StoreSwitch extends Notifier<LocalStore> {
  _StoreSwitch(this.initial);
  final LocalStore initial;
  @override
  LocalStore build() => initial;
  void change(LocalStore next) => state = next;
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
final Finder _openTrain = find.widgetWithText(TextButton, 'Open Train');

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

      // A rest after app-wide permission was granted is not a rest-prompt yes.
      clock.time = clock.time.add(const Duration(minutes: 3));
      expect(await workout.startRest(exercise), isTrue);
      await restKeeper.settled();
      await alarms.settled();
      expect(await store.settings.restAlertAllowedAfterStart(), isFalse);
      expect(phone.alarms, isEmpty);
    },
  );

  test(
    'app-wide permission already granted on the first rest never arms a reminder',
    () async {
      final session = await _seed(store, 'first-rest', clock.time);
      final rest = FakeRestAlerts(permitted: true);
      final providers = container(rest);
      final alarms = providers.read(openWorkoutReminderKeeperProvider);
      final workout = await model(providers, session);
      final exercise = session.exercises.first;

      expect(await store.settings.restAlertAsked(), isFalse);
      expect(await workout.startRest(exercise), isTrue);
      await providers.read(restAlertKeeperProvider).settled();
      await alarms.settled();
      expect(rest.asks, 0);
      expect(await store.settings.restAlertAllowedAfterStart(), isFalse);
      expect(phone.sent, isEmpty);
    },
  );

  test(
    'retired store cancellation leaves an identical new-store alarm',
    () async {
      final retired = store;
      final current = testStore();
      final key = openWorkoutAlarmKey(retired.ownerId, 'same');
      final alarm = (id: firstOpenWorkoutAlarmId, key: key);
      phone.alarms[alarm] = clock.time;
      final keeper = OpenWorkoutReminderKeeper(
        reminders: phone,
        currentStore: () => current,
        clock: clock,
        clockAhead: () => Duration.zero,
      );
      await keeper.cancel(retired, 'same');
      expect(phone.alarms, contains(alarm));
    },
  );

  test('store change during alarm read cannot cancel replacement', () async {
    final retired = store;
    final replacement = testStore();
    var active = retired;
    final alarm = (
      id: firstOpenWorkoutAlarmId,
      key: openWorkoutAlarmKey(retired.ownerId, 'same'),
    );
    phone.heldGate = Completer<void>();
    phone.heldEntered = Completer<void>();
    final keeper = OpenWorkoutReminderKeeper(
      reminders: phone,
      currentStore: () => active,
      clock: clock,
      clockAhead: () => Duration.zero,
    );
    final cancellation = keeper.cancel(retired, 'same');
    await phone.heldEntered!.future;
    active = replacement;
    phone.alarms[alarm] = clock.time;
    phone.heldGate!.complete();
    await cancellation;
    expect(phone.alarms, contains(alarm));
  });

  for (final paused in <bool>[false, true]) {
    test(
      'a denied legacy ${paused ? 'paused' : 'running'} rest does not qualify '
      'after devotional permission is granted',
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
        final rest = FakeRestAlerts(permitted: false);
        final providers = container(rest);
        final alarms = providers.read(openWorkoutReminderKeeperProvider);
        final restKeeper = providers.read(restAlertKeeperProvider);
        final workout = await model(providers, session);
        final set = exercise.sets.first;

        phone.permitted = false;
        await alarms.reconcile(store);
        await workout.setReps(set.id, 4);
        await alarms.settled();
        expect(phone.sent, isEmpty);
        expect(await store.settings.restAlertAllowedAfterStart(), isFalse);

        // Enabling a morning reminder grants app-wide OS permission.
        // It does not show whether rest alerts were allowed on that start.
        rest.permitted = true;
        phone.permitted = true;
        await restKeeper.sync();
        await alarms.reconcile(store);
        expect(await workout.setReps(set.id, 5), isTrue);
        await alarms.settled();
        expect(phone.sent, isEmpty);
        expect(await store.settings.restAlertAllowedAfterStart(), isFalse);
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
      final rest = FakeRestAlerts(permitted: false);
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
    'committed reorders and swaps move the one alarm; no-ops and refusals do not',
    () async {
      final first = exercise(
        'squat',
        position: 0,
        movementId: 'Back Squat',
        sets: 1,
      );
      final second = exercise(
        'bench',
        position: 1,
        movementId: 'Dumbbell Bench Press',
        prescription: '3 x 6-8 (RPE 7, rest 90 sec)',
        sets: 1,
      );
      final session = await store.workouts.seedSession(
        newSession(
          'edited',
          clock.time,
          owner: store.ownerId,
          planDay: 1,
          exercises: [first, second],
        ),
      );
      Future<List<SessionExercise>> stored() async =>
          (await store.workouts.readSessionById(session.id))!.exercises;
      Future<List<String>> storedOrder() async => <String>[
        for (final exercise in await stored()) exercise.id,
      ];

      await store.settings.markRestAlertAllowedAfterStart();
      final providers = container(FakeRestAlerts(permitted: true));
      providers.listen(workoutLibraryProvider, (_, _) {});
      await providers.read(workoutLibraryProvider.future);
      final alarms = providers.read(openWorkoutReminderKeeperProvider);
      final workout = await model(providers, session);

      expect(await workout.setReps(second.sets.single.id, 5), isTrue);
      await alarms.settled();
      final id = phone.alarms.keys.single;

      clock.time = clock.time.add(const Duration(minutes: 10));
      expect(await workout.moveBlock(first.id, 1), isTrue);
      await alarms.settled();
      expect(await storedOrder(), <String>[second.id, first.id]);
      expect(phone.sent, hasLength(2));
      expect(phone.alarms, <OpenWorkoutAlarm, DateTime>{id: due()});

      // Already in that place.
      clock.time = clock.time.add(const Duration(minutes: 10));
      expect(await workout.moveBlock(first.id, 1), isTrue);
      await alarms.settled();
      expect(phone.sent, hasLength(2));

      // Moving it back is an edit too.
      expect(await workout.moveBlock(first.id, 0), isTrue);
      await alarms.settled();
      expect(await storedOrder(), <String>[first.id, second.id]);
      expect(phone.sent, hasLength(3));
      expect(phone.alarms, <OpenWorkoutAlarm, DateTime>{id: due()});

      clock.time = clock.time.add(const Duration(minutes: 10));
      final lift = SwapLift(
        movementId: 'Goblet Squat',
        name: 'Dumbbell Goblet Squat',
        weightMode: first.weightMode,
      );
      expect(await workout.swap(first, lift), isTrue);
      await alarms.settled();
      expect((await stored()).first.movementId, lift.movementId);
      expect(phone.sent, hasLength(4));
      expect(phone.alarms, <OpenWorkoutAlarm, DateTime>{id: due()});

      // The second lift has reps entered, so it cannot be swapped.
      clock.time = clock.time.add(const Duration(minutes: 10));
      final refused = SwapLift(
        movementId: 'Bench Press',
        name: 'Bench Press',
        weightMode: second.weightMode,
      );
      expect(await workout.swap(second, refused), isFalse);
      await alarms.settled();
      expect((await stored()).last.movementId, second.movementId);
      expect(phone.sent, hasLength(4));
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

  test('SQLite rejects an ambiguous legacy grant after reopen', () async {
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
    final database = await openCheckedAppDatabase(
      databaseFileFor(directory, original.ownerId),
      background: false,
    );
    try {
      // Both legacy flags could have been inferred without a rest-prompt yes.
      await database
          .into(database.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'rest_alert_allowed_after_start',
              value: 'true',
            ),
          );
      await database
          .into(database.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'rest_alert_permission_observed_at_start',
              value: 'true',
            ),
          );
    } finally {
      await database.close();
    }
    final upgraded = await openLocalStoreIn(directory, background: false);
    try {
      phone.alarms[(
            id: -64,
            key: openWorkoutAlarmKey(upgraded.ownerId, 'legacy-disk'),
          )] =
          due();
      final keeper = OpenWorkoutReminderKeeper(
        reminders: phone,
        currentStore: () => upgraded,
        clock: clock,
        clockAhead: () => Duration.zero,
      );
      await keeper.reconcile(upgraded);
      expect(await upgraded.settings.restAlertAllowedAfterStart(), isFalse);
      expect(phone.alarms, isEmpty);
      await keeper.activity(upgraded, 'legacy-disk', clock.time);
      expect(phone.sent, isEmpty);

      final session = (await upgraded.workouts.readSessionById('legacy-disk'))!;
      final restKeeper = RestAlertKeeper(
        alerts: FakeRestAlerts(permitted: true),
        workouts: upgraded.workouts,
        settings: upgraded.settings,
        ownerId: upgraded.ownerId,
        clock: clock,
      );
      try {
        await upgraded.workouts.setRest(
          session.exercises.first.id,
          baseSeconds: 120,
          endsAtUtc: clock.time.toUtc().add(const Duration(minutes: 2)),
        );
        await restKeeper.sync(mayAsk: true);
        expect(await upgraded.settings.restAlertAllowedAfterStart(), isFalse);
        await keeper.activity(upgraded, session.id, clock.time);
        expect(phone.alarms, isEmpty);
      } finally {
        restKeeper.dispose();
      }
    } finally {
      await upgraded.close();
    }
    final reopened = await openLocalStoreIn(directory, background: false);
    try {
      expect(await reopened.settings.restAlertAllowedAfterStart(), isFalse);
      expect(await reopened.settings.restAlertAsked(), isTrue);
      final keeper = OpenWorkoutReminderKeeper(
        reminders: phone,
        currentStore: () => reopened,
        clock: clock,
        clockAhead: () => Duration.zero,
      );
      await keeper.reconcile(reopened);
      expect(phone.alarms, isEmpty);
      expect(phone.sent, isEmpty);
      await keeper.activity(reopened, 'legacy-disk', clock.time);
      expect(phone.sent, isEmpty);
    } finally {
      await reopened.close();
    }
  });

  test('an affirmative first rest prompt survives database reopen', () async {
    final directory = await Directory.systemTemp.createTemp('fs-rest-yes-');
    addTearDown(() => directory.delete(recursive: true));
    final original = await openLocalStoreIn(directory, background: false);
    final rest = FakeRestAlerts(permitted: false, answer: true);
    final keeper = RestAlertKeeper(
      alerts: rest,
      workouts: original.workouts,
      settings: original.settings,
      ownerId: original.ownerId,
      clock: clock,
    );
    await keeper.sync(mayAsk: true);
    expect(rest.asks, 1);
    expect(await original.settings.restAlertAllowedAfterStart(), isTrue);
    keeper.dispose();
    await original.close();
    final reopened = await openLocalStoreIn(directory, background: false);
    try {
      expect(await reopened.settings.restAlertAllowedAfterStart(), isTrue);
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
      await restarted.cancel(store, monday.id);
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
        phone.launchedByAlarm = openWorkoutAlarmKey(store.ownerId, session.id);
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

  for (final finished in <bool>[true, false]) {
    testWidgets(
      'a warm tap opens the card instead of a ${finished ? 'locked summary' : 'missing workout'}',
      (tester) async {
        final old = (await tester.runAsync(() async {
          await _seed(store, 'left-open', liftingEvening);
          final old = newSession(
            'old',
            liftingEvening.subtract(const Duration(days: 3)),
            owner: store.ownerId,
          );
          if (finished) {
            await store.workouts.seedSession(old);
            await store.workouts.finishSession(old.id, liftingEvening);
          }
          return old;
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
        ).go(ShellDestinations.sessionPath(old.day, old.id));
        await tester.pumpAndSettle();
        expect(
          finished
              ? find.textContaining('Locked.')
              : find.text('This workout is not on this phone.'),
          findsOneWidget,
        );
        await openTab(tester, 'Today');

        phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkoutPage), findsNothing);
        expect(_trainCard.hitTestable(), findsOneWidget);
      },
    );
  }

  testWidgets('unknown and closed workout keys do not navigate', (
    tester,
  ) async {
    final session = (await tester.runAsync(
      () => _seed(store, 'monday', liftingEvening),
    ))!;
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'unknown'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsNothing);
    await tester.runAsync(
      () => store.workouts.finishSession(session.id, referenceTime),
    );
    phone.responses.add(openWorkoutAlarmKey(store.ownerId, session.id));
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsNothing);
  });

  for (final finish in [true, false]) {
    testWidgets(
      'deferred action retires automatically after its workout ${finish ? 'finishes' : 'is discarded'}',
      (tester) async {
        final session = (await tester.runAsync(
          () => _seed(store, 'monday', liftingEvening),
        ))!;
        final unrelated = (await tester.runAsync(
          () => _seed(
            store,
            'other',
            liftingEvening.subtract(const Duration(days: 3)),
          ),
        ))!;
        await pumpApp(
          tester,
          store: store,
          clock: TestClock(referenceTime),
          workoutReminders: phone,
        );
        await openTab(tester, 'Walk');
        await tapVisible(
          tester,
          find.byKey(const ValueKey<String>('fs-journal-new')),
        );
        await tester.enterText(entryBox, 'Keep this draft');
        phone.responses.add(openWorkoutAlarmKey(store.ownerId, session.id));
        await tester.pumpAndSettle();
        expect(_openTrain, findsOneWidget);
        final retained = tester.widget<TextButton>(_openTrain).onPressed!;
        await tester.runAsync(
          () => store.workouts.finishSession(unrelated.id, referenceTime),
        );
        await tester.pumpAndSettle();
        expect(_openTrain, findsOneWidget);
        await tester.runAsync(() async {
          if (finish) {
            await store.workouts.finishSession(session.id, referenceTime);
          } else {
            await store.workouts.discard(
              session.id,
              owner: store.ownerId,
              day: session.day,
            );
            expect(await store.workouts.readSessionById(session.id), isNull);
          }
        });
        await tester.pumpAndSettle();
        expect(_openTrain, findsNothing);
        retained();
        await tester.pumpAndSettle();
        expect(find.byType(TrainPage), findsNothing);
        expect(_openTrain, findsNothing);
        expect(
          tester.widget<TextField>(entryBox).controller!.text,
          'Keep this draft',
        );
      },
    );
  }

  testWidgets('a deferred tap cannot navigate after the store changes', (
    tester,
  ) async {
    final other = testStore();
    await tester.runAsync(() async {
      await _seed(store, 'monday', liftingEvening);
      await _seed(other, 'monday', liftingEvening);
    });
    final selected = NotifierProvider<_StoreSwitch, LocalStore>(
      () => _StoreSwitch(store),
    );
    final providers = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWith((ref) => ref.watch(selected)),
        clockProvider.overrideWithValue(TestClock(referenceTime)),
        openWorkoutRemindersProvider.overrideWithValue(phone),
        workoutLibraryProvider.overrideWith(
          (ref) async => loadBundledWorkoutLibrary(),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: providers,
        child: const ForgedSentApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Walk');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'monday'));
    await tester.pumpAndSettle();
    expect(_openTrain, findsOneWidget);
    final retained = tester.widget<TextButton>(_openTrain).onPressed!;
    providers.read(selected.notifier).change(other);
    await tester.pumpAndSettle();
    retained();
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    providers.dispose();
  });

  testWidgets('overlapping reminder taps retire safely on store change', (
    tester,
  ) async {
    final other = testStore();
    await tester.runAsync(() async {
      await _seed(store, 'monday', liftingEvening);
      await _seed(other, 'monday', liftingEvening);
    });
    final selected = NotifierProvider<_StoreSwitch, LocalStore>(
      () => _StoreSwitch(store),
    );
    final providers = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWith((ref) => ref.watch(selected)),
        clockProvider.overrideWithValue(TestClock(referenceTime)),
        openWorkoutRemindersProvider.overrideWithValue(phone),
        workoutLibraryProvider.overrideWith(
          (ref) async => loadBundledWorkoutLibrary(),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: providers,
        child: const ForgedSentApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Walk');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    final key = openWorkoutAlarmKey(store.ownerId, 'monday');
    phone.responses.add(key);
    await tester.pumpAndSettle();
    expect(_openTrain, findsOneWidget);
    phone.responses.add(key);
    await tester.pump();
    await tester.pump();
    phone.responses.add(key);
    await tester.pump();
    await tester.pump();
    providers.read(selected.notifier).change(other);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(_openTrain, findsNothing);
    expect(find.byType(TrainPage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    providers.dispose();
  });

  testWidgets('a newer reminder remains actionable while a banner exits', (
    tester,
  ) async {
    final first = (await tester.runAsync(
      () => _seed(store, 'monday', liftingEvening),
    ))!;
    final second = (await tester.runAsync(
      () => _seed(
        store,
        'tuesday',
        liftingEvening.subtract(const Duration(days: 3)),
      ),
    ))!;
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Walk');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    await tester.enterText(entryBox, 'Draft stays');
    phone.responses.add(openWorkoutAlarmKey(store.ownerId, first.id));
    await tester.pumpAndSettle();
    phone.responses.add(openWorkoutAlarmKey(store.ownerId, second.id));
    await tester.pump();
    await tester.pump();
    await tester.runAsync(
      () => store.workouts.finishSession(first.id, referenceTime),
    );
    await tester.pumpAndSettle();
    expect(_openTrain, findsOneWidget);
    await tapVisible(tester, _openTrain);
    expect(_openTrain, findsOneWidget);
    expect(tester.widget<TextField>(entryBox).controller!.text, 'Draft stays');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-save')),
    );
    await tapVisible(tester, _openTrain);
    expect(find.byType(TrainPage), findsOneWidget);
  });

  testWidgets('cold start ignores a key for another workout', (tester) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    phone.launchedByAlarm = openWorkoutAlarmKey(store.ownerId, 'different');
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    expect(find.byType(TrainPage), findsNothing);
  });

  testWidgets('a warm tap brings the card back into view on Train', (
    tester,
  ) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Train');
    final list = find.descendant(
      of: find.byType(TrainPage),
      matching: find.byType(Scrollable),
    );
    await tester.drag(list, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(_trainCard.hitTestable(), findsNothing);

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(_trainCard.hitTestable(), findsOneWidget);
  });

  testWidgets('a reminder waits for a Walk journal draft', (tester) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Walk');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    await tester.enterText(entryBox, 'Keep writing on Walk');

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'Keep writing on Walk',
    );
    expect(_trainCard, findsNothing);

    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-save')),
    );
    await tapVisible(tester, _openTrain);
    expect(_trainCard.hitTestable(), findsOneWidget);
    expect(_openTrain, findsNothing);
  });

  testWidgets('a banner dismissed from outside comes back on the next tap', (
    tester,
  ) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Walk');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    await tester.enterText(entryBox, 'Still here after the banner');

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(_openTrain, findsOneWidget);

    ScaffoldMessenger.of(
      tester.element(find.byType(MaterialBanner)),
    ).removeCurrentMaterialBanner(reason: MaterialBannerClosedReason.dismiss);
    await tester.pumpAndSettle();
    expect(_openTrain, findsNothing);

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(_openTrain, findsOneWidget);
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'Still here after the banner',
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-save')),
    );
    await tapVisible(tester, _openTrain);
    expect(_trainCard.hitTestable(), findsOneWidget);
  });

  testWidgets('a reminder leaves the Finish question and workout open', (
    tester,
  ) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Train');
    await tapVisible(tester, _trainCard);
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tapVisible(tester, finishWorkoutButton);
    final goBack = find.byKey(const ValueKey<String>('fs-finish-back'));
    expect(goBack, findsOneWidget);

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(goBack.hitTestable(), findsOneWidget);
    await tapVisible(tester, goBack);
    expect(find.byType(WorkoutPage), findsOneWidget);
    tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack();
    await tester.pumpAndSettle();
    await tapVisible(tester, _openTrain);
    expect(_trainCard.hitTestable(), findsOneWidget);
  });

  testWidgets('a reminder leaves the Settings time picker in place', (
    tester,
  ) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      reminders: FakeReminders(),
      workoutReminders: phone,
    );
    await openSettings(tester);
    await tapVisible(tester, find.byKey(const ValueKey<String>('fs-reminder')));
    final time = find.byKey(const ValueKey<String>('fs-reminder-time'));
    await tapVisible(tester, time);

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tapVisible(tester, find.text('PM'));
    await tapVisible(tester, find.text('OK'));
    expect(find.text('AT 6:00 PM'), findsOneWidget);
    expect(_trainCard, findsNothing);

    await tapVisible(tester, _openTrain);
    expect(_trainCard.hitTestable(), findsOneWidget);
  });

  testWidgets('a warm tap preserves a workout left open in the Train tab', (
    tester,
  ) async {
    await tester.runAsync(() => _seed(store, 'left-open', liftingEvening));
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(referenceTime),
      workoutReminders: phone,
    );
    await openTab(tester, 'Train');
    await tapVisible(tester, _trainCard);
    final reps = repsField(0, 0);
    await typeNumber(tester, reps, '9');
    final workout = tester.state(find.byType(WorkoutPage));
    await openTab(tester, 'Today');

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(WorkoutPage)), same(workout));
    await showOnWorkoutPage(tester, reps);
    final repsInput = find.descendant(
      of: reps,
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(repsInput).controller!.text, '9');
    expect(_openTrain, findsOneWidget);

    tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack();
    await tester.pumpAndSettle();
    await tapVisible(tester, _openTrain);
    expect(_trainCard.hitTestable(), findsOneWidget);
  });

  testWidgets('a warm tap brings the Train journal draft back intact', (
    tester,
  ) async {
    final session = (await tester.runAsync(() async {
      await _seed(
        store,
        'left-open',
        liftingEvening.subtract(const Duration(days: 3)),
      );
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

    phone.responses.add(openWorkoutAlarmKey(store.ownerId, 'left-open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'Only in this draft',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-save')),
    );
    await tapVisible(tester, _openTrain);
    expect(_trainCard.hitTestable(), findsOneWidget);
  });
}
