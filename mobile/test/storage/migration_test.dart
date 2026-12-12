import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';

import '../features/workout/workout_repository_contract.dart';
import 'generated_migrations/schema.dart';
import 'generated_migrations/schema_v1.dart' as v1;
import 'generated_migrations/schema_v2.dart' as v2;
import 'generated_migrations/schema_v3.dart' as v3;
import 'generated_migrations/schema_v4.dart' as v4;
import 'generated_migrations/schema_v5.dart' as v5;

/// Schema migrations, tested against the frozen schema of every version
/// in `drift_schemas/`.
///
/// When a table changes:
/// 1. raise `schemaVersion` and add a step to `_upgradeSteps` in
///    `app_database.dart`;
/// 2. `dart run build_runner build`;
/// 3. `dart run drift_dev schema dump lib/src/storage/app_database.dart drift_schemas/`;
/// 4. `dart run drift_dev schema steps drift_schemas/ lib/src/storage/app_database.steps.dart`;
/// 5. `dart run drift_dev schema generate --data-classes --companions drift_schemas/ test/storage/generated_migrations/`;
/// 6. add the new version to the tests below.
void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  /// What a member who used build step S1 has in his file: the devotional
  /// checked on one day, checked and cleared on another, and the preview
  /// points switch turned on.
  Future<void> writeS1Rows(v1.DatabaseAtV1 old, {required String owner}) async {
    Future<void> event(
      String id,
      String day,
      int counter, {
      required bool done,
      String? replaces,
    }) => old
        .into(old.completionEvents)
        .insert(
          v1.CompletionEventsCompanion.insert(
            id: id,
            ownerId: owner,
            day: day,
            item: 'devotional',
            done: done ? 1 : 0,
            counter: counter,
            tappedAtUtcMs: 1794560000000 + counter,
            utcOffsetMinutes: -300,
            replacesEventId: Value(replaces),
          ),
        );
    Future<void> state(String day, String latest, int counter, bool done) => old
        .into(old.dayStates)
        .insert(
          v1.DayStatesCompanion.insert(
            ownerId: owner,
            day: day,
            item: 'devotional',
            done: done ? 1 : 0,
            latestEventId: latest,
            latestCounter: counter,
          ),
        );

    await event('e1', '2026-11-11', 1, done: true);
    await state('2026-11-11', 'e1', 1, true);
    await event('e2', '2026-11-12', 2, done: true);
    await event('e3', '2026-11-12', 3, done: false, replaces: 'e2');
    await state('2026-11-12', 'e3', 3, false);
    await old
        .into(old.appSettings)
        .insert(
          v1.AppSettingsCompanion.insert(
            key: 'show_preview_points',
            value: 'true',
          ),
        );
  }

  test(
    'version 1 migrates to version 6 with exactly the frozen schema',
    () async {
      final connection = await verifier.startAt(1);
      final database = AppDatabase(connection);
      addTearDown(database.close);

      await verifier.migrateAndValidate(database, 6);
    },
  );

  test('a new install is created at version 6 with the same schema', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, 6);

    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 6);
  });

  test(
    'the rows of version 1 are all still there after the migration',
    () async {
      final schema = await verifier.schemaAt(1);
      final old = v1.DatabaseAtV1(schema.newConnection());
      await writeS1Rows(old, owner: 'local-a');
      await old.close();

      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 6);

      final events = await (database.select(
        database.completionEvents,
      )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
      expect(events.map((e) => e.id), <String>['e1', 'e2', 'e3']);
      expect(events.map((e) => e.done), <bool>[true, true, false]);
      expect(events.map((e) => e.day), <String>[
        '2026-11-11',
        '2026-11-12',
        '2026-11-12',
      ]);
      expect(events.last.replacesEventId, 'e2');
      expect(events.first.tappedAtUtcMs, 1794560000001);
      expect(events.first.utcOffsetMinutes, -300);

      final states = await (database.select(
        database.dayStates,
      )..orderBy([(t) => OrderingTerm.asc(t.day)])).get();
      expect(
        states.map((s) => (s.day, s.done, s.latestEventId)),
        <(String, bool, String)>[
          ('2026-11-11', true, 'e1'),
          ('2026-11-12', false, 'e3'),
        ],
      );

      final settings = await database.select(database.appSettings).get();
      expect(settings.single.key, 'show_preview_points');
      expect(settings.single.value, 'true');

      // The new tables are there and empty.
      expect(await database.select(database.workoutPlans).get(), isEmpty);
      expect(await database.select(database.workoutSessions).get(), isEmpty);
      expect(await database.select(database.workoutExercises).get(), isEmpty);
      expect(await database.select(database.workoutSets).get(), isEmpty);
    },
  );

  test('version 2 migrates to version 6 with exactly the frozen schema, and '
      'the journal and the rows of version 1 are all still there', () async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.customStatement(
      'INSERT INTO completion_events VALUES '
      "('e1', 'local-a', '2026-11-12', 'devotional', 1, 1, 1794483000000, "
      '-300, NULL)',
    );
    await old.customStatement(
      'INSERT INTO day_states VALUES '
      "('local-a', '2026-11-12', 'devotional', 1, 'e1', 1)",
    );
    await old.customStatement(
      "INSERT INTO app_settings VALUES ('show_preview_points', 'true')",
    );
    await old.customStatement(
      'INSERT INTO journal_entries (id, owner_id, day, created_at_utc_ms, '
      'utc_offset_minutes, body, body_format, source, prompt, '
      'edited_at_utc_ms, deleted_at_utc_ms, revision) VALUES '
      "('j1', 'local-a', '2026-11-19', 1795089600000, -420, "
      "'Written before the workout tables.', 'plain', 'pen', '', NULL, NULL, 1)",
    );
    await old.customStatement(
      'INSERT INTO journal_changes (id, owner_id, entry_id, kind, revision, '
      'counter, at_utc_ms, utc_offset_minutes) VALUES '
      "('c1', 'local-a', 'j1', 'save', 1, 1, 1795089600000, -420)",
    );
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 6);

    final entry = (await database.select(database.journalEntries).get()).single;
    expect(
      (entry.id, entry.ownerId, entry.day, entry.body, entry.revision),
      ('j1', 'local-a', '2026-11-19', 'Written before the workout tables.', 1),
    );
    expect(entry.createdAtUtcMs, 1795089600000);
    final change =
        (await database.select(database.journalChanges).get()).single;
    expect((change.id, change.entryId, change.kind), ('c1', 'j1', 'save'));
    final event =
        (await database.select(database.completionEvents).get()).single;
    expect((event.id, event.done), ('e1', true));
    final state = (await database.select(database.dayStates).get()).single;
    expect((state.day, state.latestEventId), ('2026-11-12', 'e1'));
    final setting = (await database.select(database.appSettings).get()).single;
    expect((setting.key, setting.value), ('show_preview_points', 'true'));

    // The new tables are there and empty.
    expect(await database.select(database.workoutPlans).get(), isEmpty);
    expect(await database.select(database.workoutSessions).get(), isEmpty);
    expect(await database.select(database.workoutExercises).get(), isEmpty);
    expect(await database.select(database.workoutSets).get(), isEmpty);
  });

  /// What a member who used build step S3 has in his file: one workout in
  /// progress, with two exercises and a set logged. Written as that build
  /// wrote it: the sessions table has no superset column yet.
  Future<void> writeS3Workout(
    v3.DatabaseAtV3 old, {
    required String owner,
  }) async {
    await old.customStatement(
      'INSERT INTO workout_sessions (id, owner_id, day, program, plan_day, '
      'plan_week, title, session_type, minutes, started_at_utc_ms, '
      'start_utc_offset_minutes, finished_at_utc_ms, '
      'finish_utc_offset_minutes, finish_event_id) VALUES '
      "('s1', ?, '2026-11-09', 'Forged', 1, 1, 'Full Body A: Back Squat', "
      "'Core', 45, 1794272400000, -420, NULL, NULL, 's1-finish')",
      <Object?>[owner],
    );
    await old.customStatement(
      'INSERT INTO workout_exercises (id, session_id, position, movement_id, '
      'name, prescription, measure, weight_mode, rest_base_seconds, '
      'rest_ends_at_utc_ms, rest_paused_seconds) VALUES '
      "('e0', 's1', 0, 'Cable Curl', 'Cable Curl', "
      "'Superset A1: 3 x 12 (RIR 3). Go straight to A2', 'reps', 'required', "
      "90, NULL, NULL), "
      "('e1', 's1', 1, 'Overhead Triceps Extension', "
      "'Cable Overhead Triceps Extension', "
      "'Superset A2: 3 x 12 (RIR 3). Rest 45 to 60 sec, then back to A1', "
      "'reps', 'required', 60, NULL, NULL)",
    );
    await old.customStatement(
      'INSERT INTO workout_sets (id, exercise_id, position, target, reps, '
      'weight_lb, ticked) VALUES '
      "('e0-s0', 'e0', 0, '12', 12, 40.0, 0), ('e0-s1', 'e0', 1, '12', NULL, "
      "NULL, 0), ('e1-s0', 'e1', 0, '12', NULL, NULL, 0)",
    );
  }

  test('version 3 migrates to version 6 with exactly the frozen schema: a '
      'workout already in the file is as it was, and its new column is '
      'empty', () async {
    final schema = await verifier.schemaAt(3);
    final old = v3.DatabaseAtV3(schema.newConnection());
    await writeS3Workout(old, owner: 'local-a');
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 6);

    final session =
        (await database.select(database.workoutSessions).get()).single;
    expect(
      (session.id, session.ownerId, session.day, session.planDay),
      ('s1', 'local-a', '2026-11-09', 1),
    );
    expect(session.title, 'Full Body A: Back Squat');
    expect(session.startedAtUtcMs, 1794272400000);
    expect(session.finishedAtUtcMs, isNull);
    expect(session.finishEventId, 's1-finish');
    // The row was started without a mark and is not given one.
    expect(session.supersetPlaces, isNull);

    final exercises = await (database.select(
      database.workoutExercises,
    )..orderBy([(t) => OrderingTerm.asc(t.position)])).get();
    expect(exercises.map((e) => (e.id, e.movementId, e.restBaseSeconds)), [
      ('e0', 'Cable Curl', 90),
      ('e1', 'Overhead Triceps Extension', 60),
    ]);
    final sets = await (database.select(
      database.workoutSets,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(sets.map((s) => (s.id, s.reps, s.weightLb)), [
      ('e0-s0', 12, 40.0),
      ('e0-s1', null, null),
      ('e1-s0', null, null),
    ]);
  });

  test('a version 3 file on disk opens in this build as the app opens it: '
      'the workout he started is still his to log, with no superset group, '
      'and the next one he starts keeps its mark', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v4-migrate-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    // The file an S3 build left behind: version 3, under his profile id.
    final owner = await loadOrCreateLocalProfileId(folder);
    final file = databaseFileFor(folder, owner);
    final old = v3.DatabaseAtV3(NativeDatabase(file));
    await writeS3Workout(old, owner: owner);
    expect(
      (await old.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      ),
      3,
    );
    await old.close();

    // This build starts: the same call `main` makes.
    final store = await openLocalStoreIn(folder, background: false);
    addTearDown(store.close);
    const nov9 = LocalDate(2026, 11, 9);

    final before = (await store.workouts.watchSession(owner, nov9).first)!;
    expect(before.finished, isFalse);
    expect(before.exercises.first.sets.first.reps, 12);
    expect(before.exercises.first.sets.first.weightLb, 40);
    // Its prescriptions say "Superset", and still it has no mark: the
    // update does not fill one in.
    expect(before.superset, isEmpty);
    expect(before.supersetLabels, <String?>[null, null]);

    // It can still be logged and finished.
    await store.workouts.setReps('e0-s1', 11);
    await store.workouts.finishSession('s1', DateTime.utc(2026, 11, 10, 2));
    final after = (await store.workouts.watchSession(owner, nov9).first)!;
    expect(after.finished, isTrue);
    expect(after.finishedAtUtc!.isAfter(after.startedAtUtc), isTrue);
    expect(after.exercises.first.sets[1].reps, 11);
    expect(after.superset, isEmpty);

    // A workout started by this build keeps its mark.
    await store.workouts.startSession(
      newSession(
        's2',
        DateTime(2026, 11, 12, 18, 10),
        owner: owner,
        superset: <int>[0, 1],
      ),
    );
    expect(
      (await store.workouts.watchSession(owner, nov12).first)!.superset,
      <int>[0, 1],
    );
  });

  test('a version 1 file on disk opens in this build as the app opens it: '
      'what he checked is still checked, and he can log a workout', () async {
    final folder = await Directory.systemTemp.createTemp('fs-s3-migrate-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    // The file an S1 build left behind: version 1, under his profile id.
    final owner = await loadOrCreateLocalProfileId(folder);
    final file = databaseFileFor(folder, owner);
    final old = v1.DatabaseAtV1(NativeDatabase(file));
    await writeS1Rows(old, owner: owner);
    expect(
      (await old.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      ),
      1,
    );
    await old.close();

    // The S3 build starts: the same call `main` makes.
    final store = await openLocalStoreIn(folder, background: false);
    addTearDown(store.close);

    expect(store.ownerId, owner);
    const nov11 = LocalDate(2026, 11, 11);
    expect(
      (await store.days.watchDay(owner, nov11).first).isDone(
        DayItems.devotional,
      ),
      isTrue,
    );
    expect(
      (await store.days.watchDay(owner, nov12).first).isDone(
        DayItems.devotional,
      ),
      isFalse,
    );
    expect(
      await store.days.eventsFor(owner, nov12, DayItems.devotional),
      hasLength(2),
    );
    expect(await store.days.watchDoneByDay(owner).first, {
      nov11: {DayItems.devotional},
    });
    expect(await store.settings.watchShowPreviewPoints().first, isTrue);

    // The counter carries on from where version 1 left it, and the new
    // tables work.
    await store.workouts.ensurePlan(
      owner,
      () => WorkoutPlan.startingFor(nov12),
    );
    await store.workouts.startSession(
      newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
    );
    await store.workouts.setReps('s1-squat-s0', 5);
    await store.workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));
    final day = await store.days.watchDay(owner, nov12).first;
    expect(day.isDone(DayItems.workout), isTrue);
    expect(day.items[DayItems.workout]!.latestCounter, 4);
  });

  test('an ordinary version 4 file on disk opens in this build as the app '
      'opens it, and a tap after the update takes effect at once', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v4-start-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    const d1 = '11111111-1111-4111-8111-111111111111';
    const d2 = '22222222-2222-4222-8222-222222222222';
    const w1 = '33333333-3333-4333-8333-333333333333';
    const tap = '44444444-4444-4444-8444-444444444444';
    // What a build at version 4 left: the devotional checked and cleared,
    // the workout box checked, each with its day state.
    final owner = await loadOrCreateLocalProfileId(folder);
    final old = v4.DatabaseAtV4(NativeDatabase(databaseFileFor(folder, owner)));
    for (final (id, item, done, counter, replaces)
        in <(String, String, bool, int, String?)>[
          (d1, 'devotional', true, 1, null),
          (d2, 'devotional', false, 2, d1),
          (w1, 'workout', true, 3, null),
        ]) {
      await old.customStatement(
        'INSERT INTO completion_events (id, owner_id, day, item, done, '
        'counter, tapped_at_utc_ms, utc_offset_minutes, replaces_event_id) '
        "VALUES ('$id', '$owner', '2026-11-12', '$item', ${done ? 1 : 0}, "
        "$counter, ${1794560000000 + counter}, -420, "
        "${replaces == null ? 'NULL' : "'$replaces'"})",
      );
    }
    for (final (item, done, latest, counter) in <(String, bool, String, int)>[
      ('devotional', false, d2, 2),
      ('workout', true, w1, 3),
    ]) {
      await old.customStatement(
        'INSERT INTO day_states (owner_id, day, item, done, latest_event_id, '
        "latest_counter) VALUES ('$owner', '2026-11-12', '$item', "
        "${done ? 1 : 0}, '$latest', $counter)",
      );
    }
    await old.close();

    // This build starts: the same call `main` makes.
    final store = await openLocalStoreIn(folder, background: false);
    addTearDown(store.close);
    var shown = await store.days.watchDay(owner, nov12).first;
    expect(shown.isDone(DayItems.devotional), isFalse);
    expect(shown.isDone(DayItems.workout), isTrue);
    expect(
      (await store.days.eventsFor(
        owner,
        nov12,
        DayItems.devotional,
      )).map((e) => (e.id, e.chainLength)),
      <(String, int?)>[(d1, 1), (d2, 2)],
    );

    // He checks the devotional again: the tap replaces d2, one longer, and
    // the box shows it at once, also on a screen already watching the day.
    final heard = expectLater(
      store.days.watchDay(owner, nov12),
      emitsThrough(
        predicate<DayRecord>(
          (d) =>
              d.isDone(DayItems.devotional) &&
              d.items[DayItems.devotional]!.latestEventId == tap,
          'the devotional checked by the tap',
        ),
      ),
    );
    await store.days.record(
      CompletionEvent(
        id: tap,
        ownerId: owner,
        day: nov12,
        item: DayItems.devotional,
        done: true,
        tappedAtUtc: DateTime.utc(2026, 11, 12, 15),
        utcOffset: const Duration(hours: -7),
      ),
    );
    await heard;
    shown = await store.days.watchDay(owner, nov12).first;
    expect(shown.isDone(DayItems.devotional), isTrue);
    expect(shown.items[DayItems.devotional]!.latestEventId, tap);
    final events = await store.days.eventsFor(
      owner,
      nov12,
      DayItems.devotional,
    );
    expect(events.map((e) => (e.id, e.chainLength, e.replacesEventId)).last, (
      tap,
      3,
      d2,
    ));
    expect(shown.isDone(DayItems.workout), isTrue);
  });

  test('a migrated file opens again without migrating twice', () async {
    final folder = await Directory.systemTemp.createTemp('fs-s3-migrate-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    final owner = await loadOrCreateLocalProfileId(folder);
    final old = v1.DatabaseAtV1(NativeDatabase(databaseFileFor(folder, owner)));
    await writeS1Rows(old, owner: owner);
    await old.close();

    final first = await openLocalStoreIn(folder, background: false);
    await first.workouts.startSession(
      newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
    );
    await first.close();

    final second = await openLocalStoreIn(folder, background: false);
    addTearDown(second.close);
    expect((await second.workouts.watchSession(owner, nov12).first)!.id, 's1');
    expect(
      await second.days.eventsFor(owner, nov12, DayItems.devotional),
      hasLength(2),
    );
  });

  /// Rows of a file at version 4: two boxes tapped in turn, their day
  /// states, a plan, a finished workout and one in progress on the next
  /// day, each with an exercise and a logged set. Written with SQL so that
  /// each version's test can use the same rows.
  Future<void> writeV4Rows(GeneratedDatabase old) async {
    Future<void> event(
      String id,
      String item,
      int counter, {
      required bool done,
      String? replaces,
      String day = '2026-12-10',
    }) => old.customStatement(
      'INSERT INTO completion_events (id, owner_id, day, item, done, counter, '
      'tapped_at_utc_ms, utc_offset_minutes, replaces_event_id) VALUES '
      "('$id', 'local-a', '$day', '$item', ${done ? 1 : 0}, $counter, "
      '${1794560000000 + counter}, -420, '
      "${replaces == null ? 'NULL' : "'$replaces'"})",
    );
    // The devotional and the workout box, tapped in turn: the counter runs
    // across both, so it cannot be copied as a chain length.
    await event('d1', 'devotional', 1, done: true);
    await event('w1', 'workout', 2, done: true);
    await event('d2', 'devotional', 3, done: false, replaces: 'd1');
    await event('w2', 'workout', 4, done: false, replaces: 'w1');
    // A recheck stored before version 5 could name no event, or an older
    // one: the migration links it to the event before it in its box.
    await event('d3', 'devotional', 5, done: true);
    await event('d4', 'devotional', 8, done: false, replaces: 'd2');
    // Another day starts again at 1.
    await event('n1', 'devotional', 6, done: true, day: '2026-12-11');
    // A link to an event of another item on the same day does not continue
    // that box's chain.
    await event(
      'x1',
      'workout',
      7,
      done: true,
      day: '2026-12-11',
      replaces: 'n1',
    );
    for (final (day, item, done, latest, counter)
        in <(String, String, bool, String, int)>[
          ('2026-12-10', 'devotional', false, 'd4', 8),
          ('2026-12-10', 'workout', false, 'w2', 4),
          ('2026-12-11', 'devotional', true, 'n1', 6),
          ('2026-12-11', 'workout', true, 'x1', 7),
        ]) {
      await old.customStatement(
        'INSERT INTO day_states (owner_id, day, item, done, latest_event_id, '
        "latest_counter) VALUES ('local-a', '$day', '$item', ${done ? 1 : 0}, "
        "'$latest', $counter)",
      );
    }
    await old.customStatement(
      'INSERT INTO workout_plans (owner_id, program, equipment, rest_weekday, '
      "lift_weekdays, fourth_day, start_day) VALUES ('local-a', 'Forged', "
      "'Home dumbbells', 3, '4,6,1', 1, '2026-11-05')",
    );
    for (final (id, day, finished) in <(String, String, bool)>[
      ('s1', '2026-11-11', true),
      ('s2', '2026-11-12', false),
    ]) {
      await old.customStatement(
        'INSERT INTO workout_sessions (id, owner_id, day, program, plan_day, '
        'plan_week, title, session_type, minutes, started_at_utc_ms, '
        'start_utc_offset_minutes, finished_at_utc_ms, '
        "finish_utc_offset_minutes, finish_event_id) VALUES ('$id', "
        "'local-a', '$day', 'Forged', 1, 1, 'Full Body A', 'Core', 45, "
        "1794500000000, -420, ${finished ? '1794503000000' : 'NULL'}, "
        "${finished ? '-420' : 'NULL'}, '$id-finish')",
      );
      // A superset mark saved at version 4 on the finished one.
      if (finished) {
        await old.customStatement(
          "UPDATE workout_sessions SET superset_places = '0,1' WHERE id = '$id'",
        );
      }
      await old.customStatement(
        'INSERT INTO workout_exercises (id, session_id, position, '
        'movement_id, name, prescription, measure, weight_mode, '
        "rest_base_seconds) VALUES ('$id-e0', '$id', 0, 'Back Squat', "
        "'Back Squat', '3 x 5', 'reps', 'required', 120)",
      );
      // A rest running on the workout in progress.
      if (!finished) {
        await old.customStatement(
          'UPDATE workout_exercises SET rest_ends_at_utc_ms = 1794560100000 '
          "WHERE id = '$id-e0'",
        );
      }
      await old.customStatement(
        'INSERT INTO workout_sets (id, exercise_id, position, target, reps, '
        "weight_lb, ticked) VALUES ('$id-e0-s0', '$id-e0', 0, '5', 5, 135.0, 0)",
      );
    }
  }

  /// R2's chain lengths and links that slice 3's step from 4 to 5 gives the
  /// events of [writeV4Rows], in the order of the counter.
  const builtByStep5 = <(String, int, String?)>[
    ('d1', 1, null),
    ('w1', 1, null),
    ('d2', 2, 'd1'),
    ('w2', 2, 'w1'),
    ('d3', 3, 'd2'),
    ('n1', 1, null),
    ('x1', 1, null),
    // It named d2, which skips d3: it is linked to d3.
    ('d4', 4, 'd3'),
  ];

  Future<void> setChains(
    GeneratedDatabase database,
    List<(String, int, String?)> chains,
  ) async {
    for (final (id, chain, replaces) in chains) {
      await database.customStatement(
        'UPDATE completion_events SET chain_length = $chain, '
        "replaces_event_id = ${replaces == null ? 'NULL' : "'$replaces'"} "
        "WHERE id = '$id'",
      );
    }
  }

  /// What a file at version 6 must hold after [writeV4Rows], whichever way
  /// it got there: every count, the events' chain lengths and links as
  /// [chains] says, the day states as they were, and slice 4's send states,
  /// plan marks and kept workouts, with every exercise and set linked and
  /// logged as before.
  Future<void> expectV4RowsAtV6(
    AppDatabase database, {
    List<(String, int, String?)> chains = builtByStep5,
    String eventSendState = 'pending',
  }) async {
    final events = await (database.select(
      database.completionEvents,
    )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
    expect(events.map((r) => (r.id, r.chainLength, r.replacesEventId)), chains);
    expect(events.map((r) => r.sendState).toSet(), {eventSendState});
    final states = await (database.select(
      database.dayStates,
    )..orderBy([(t) => OrderingTerm.asc(t.latestCounter)])).get();
    expect(
      states.map((s) => (s.day, s.item, s.done, s.latestEventId)),
      <(String, String, bool, String)>[
        ('2026-12-10', 'workout', false, 'w2'),
        ('2026-12-11', 'devotional', true, 'n1'),
        ('2026-12-11', 'workout', true, 'x1'),
        ('2026-12-10', 'devotional', false, 'd4'),
      ],
    );
    final sessions = await (database.select(
      database.workoutSessions,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(
      sessions.map(
        (s) => (
          s.id,
          s.day,
          s.startedAtUtcMs,
          s.finishedAtUtcMs,
          s.finishUtcOffsetMinutes,
          s.finishEventId,
          s.supersetPlaces,
        ),
      ),
      [
        (
          's1',
          '2026-11-11',
          1794500000000,
          1794503000000,
          -420,
          's1-finish',
          '0,1',
        ),
        ('s2', '2026-11-12', 1794500000000, null, null, 's2-finish', null),
      ],
    );
    // The exercises still name their sessions, and what he logged is there.
    final exercises = await (database.select(
      database.workoutExercises,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(exercises.map((e) => (e.id, e.sessionId, e.restEndsAtUtcMs)), [
      ('s1-e0', 's1', null),
      ('s2-e0', 's2', 1794560100000),
    ]);
    final sets = await (database.select(
      database.workoutSets,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(sets.map((x) => (x.id, x.exerciseId, x.reps, x.weightLb)), [
      ('s1-e0-s0', 's1-e0', 5, 135.0),
      ('s2-e0-s0', 's2-e0', 5, 135.0),
    ]);
  }

  /// Slice 4's own outcome of its step from 5 to 6 on [writeV4Rows]: every
  /// finished workout pending, one in progress with no send state, the plan
  /// marked as made by the app with nothing to send, and no key of one
  /// workout per day left.
  Future<void> expectStep6Marks(AppDatabase database) async {
    final plan = await database.select(database.workoutPlans).getSingle();
    expect(
      (plan.madeByApp, plan.sendState, plan.latestChangeId),
      (true, 'none', null),
    );
    // What he had set is kept as it was: none of it is the app's default.
    expect(
      (plan.program, plan.equipment, plan.restWeekday, plan.liftWeekdays),
      ('Forged', 'Home dumbbells', 3, '4,6,1'),
    );
    expect((plan.fourthDay, plan.startDay), (true, '2026-11-05'));
    final sessions = await (database.select(
      database.workoutSessions,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(sessions.map((s) => (s.id, s.sendState)), [
      ('s1', 'pending'),
      ('s2', null),
    ]);
    await database.customStatement(
      'INSERT INTO workout_sessions (id, owner_id, day, program, plan_day, '
      'plan_week, title, session_type, minutes, started_at_utc_ms, '
      "start_utc_offset_minutes, finish_event_id) VALUES ('s3', 'local-a', "
      "'2026-11-12', 'Forged', 1, 1, 'Second', 'Core', 45, 1794560000000, "
      "-420, 's3-finish')",
    );
    expect(await database.select(database.workoutSessions).get(), hasLength(3));
  }

  Future<int> userVersion(AppDatabase database) async =>
      (await database.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version');

  test('version 4 migrates to version 6 with exactly the frozen schema, '
      "through slice 3's step and then slice 4's: each event gets the chain "
      'length its links imply, the day states are kept, every event and every '
      'finished workout is pending, a workout in progress has no send state, '
      'a plan is marked as made by the app with nothing to send, and a day '
      'can then hold a second workout', () async {
    final schema = await verifier.schemaAt(4);
    final old = v4.DatabaseAtV4(schema.newConnection());
    await writeV4Rows(old);
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 6);
    await expectV4RowsAtV6(database);
    await expectStep6Marks(database);
  });

  test("a version 5 file, as slice 3 leaves it, migrates to version 6 with "
      'exactly the frozen schema: chain lengths and links stay as version 5 '
      'had them, even a branch that the step from 4 to 5 would not build, '
      'and the send states are added', () async {
    final schema = await verifier.schemaAt(5);
    final old = v5.DatabaseAtV5(schema.newConnection());
    await writeV4Rows(old);
    // A valid version 5 history that differs from the counter's order: d3
    // and d4 each replace d2 (an event that arrived from elsewhere, as R2
    // allows), both with chain length 3.
    final branched = <(String, int, String?)>[
      ('d1', 1, null),
      ('w1', 1, null),
      ('d2', 2, 'd1'),
      ('w2', 2, 'w1'),
      ('d3', 3, 'd2'),
      ('n1', 1, null),
      ('x1', 1, null),
      ('d4', 3, 'd2'),
    ];
    await setChains(old, branched);
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 6);
    await expectV4RowsAtV6(database, chains: branched);
    await expectStep6Marks(database);
  });

  test('an update to version 5 that was cut off after its step and before '
      'its number was recorded opens again with the same chain lengths, '
      'links and day states, and goes on to version 6', () async {
    final schema = await verifier.schemaAt(5);
    final old = v5.DatabaseAtV5(schema.newConnection());
    await writeV4Rows(old);
    // Slice 3's step ran whole (it is one transaction), but the new number
    // was not recorded.
    await setChains(old, builtByStep5);
    await old.customStatement('PRAGMA user_version = 4');
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await expectV4RowsAtV6(database);
    await expectStep6Marks(database);
    expect(await userVersion(database), 6);
  });

  test('an update to version 6 that was cut off after its step and before '
      'its number was recorded opens again with everything kept as it was, '
      'and no send state, refusal or plan mark is put back', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v6-cutoff-');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}${Platform.pathSeparator}db.sqlite');
    var database = AppDatabase(NativeDatabase(file));
    await writeV4Rows(database);
    // What both steps would have left, then what the sync worker could have
    // changed since: every event uploaded, the finished workout refused with
    // its reason, and the plan set by him and pending.
    await setChains(database, builtByStep5);
    await database.customStatement(
      "UPDATE completion_events SET send_state = 'uploaded'",
    );
    await database.customStatement(
      "UPDATE workout_sessions SET send_state = 'refused', "
      "refusal_reason = 'too-large' WHERE id = 's1'",
    );
    await database.customStatement(
      "UPDATE workout_plans SET made_by_app = 0, send_state = 'pending', "
      "latest_change_id = 'c1'",
    );
    await database.customStatement('PRAGMA user_version = 5');
    await database.close();

    database = AppDatabase(NativeDatabase(file));
    addTearDown(database.close);
    expect(await userVersion(database), 6);
    await expectV4RowsAtV6(database, eventSendState: 'uploaded');
    final sessions = await (database.select(
      database.workoutSessions,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(sessions.map((s) => (s.id, s.sendState, s.refusalReason)), [
      ('s1', 'refused', 'too-large'),
      ('s2', null, null),
    ]);
    final plan = await database.select(database.workoutPlans).getSingle();
    expect(
      (plan.madeByApp, plan.sendState, plan.latestChangeId),
      (false, 'pending', 'c1'),
    );
    expect(
      (plan.equipment, plan.restWeekday, plan.liftWeekdays, plan.startDay),
      ('Home dumbbells', 3, '4,6,1', '2026-11-05'),
    );
  });

  test('a day\'s sessions are read through the (owner, day) index, which '
      'allows more than one session a day', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final plan = await database
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT * FROM workout_sessions '
          "WHERE owner_id = 'a' AND day = '2026-11-09'",
        )
        .get();
    expect(
      plan.map((row) => row.read<String>('detail')).join(' '),
      contains('workout_sessions_owner_day'),
    );
    final index = await database
        .customSelect(
          "SELECT [unique] AS u FROM pragma_index_list('workout_sessions') "
          "WHERE name = 'workout_sessions_owner_day'",
        )
        .getSingle();
    expect(index.read<int>('u'), 0);
  });
}
