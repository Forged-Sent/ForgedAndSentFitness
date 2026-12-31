import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/rule_r2.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../features/workout/workout_repository_contract.dart';
import 'generated_migrations/schema.dart';
import 'generated_migrations/schema_v1.dart' as v1;
import 'generated_migrations/schema_v2.dart' as v2;
import 'generated_migrations/schema_v3.dart' as v3;
import 'generated_migrations/schema_v4.dart' as v4;
import 'generated_migrations/schema_v5.dart' as v5;
import 'generated_migrations/schema_v6.dart' as v6;
import 'generated_migrations/schema_v7.dart' as v7;
import '../support/event_ids.dart';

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

    await event(eid('e1'), '2026-11-11', 1, done: true);
    await state('2026-11-11', eid('e1'), 1, true);
    await event(eid('e2'), '2026-11-12', 2, done: true);
    await event(eid('e3'), '2026-11-12', 3, done: false, replaces: eid('e2'));
    await state('2026-11-12', eid('e3'), 3, false);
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
    'version 1 migrates to version 8 with exactly the frozen schema',
    () async {
      final connection = await verifier.startAt(1);
      final database = AppDatabase(connection);
      addTearDown(database.close);

      await verifier.migrateAndValidate(database, 8);
    },
  );

  test('a new install is created at version 8 with the same schema', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, 8);

    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 8);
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
      await verifier.migrateAndValidate(database, 8);

      final events = await (database.select(
        database.completionEvents,
      )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
      expect(events.map((e) => e.id), <String>[
        eid('e1'),
        eid('e2'),
        eid('e3'),
      ]);
      expect(events.map((e) => e.done), <bool>[true, true, false]);
      expect(events.map((e) => e.day), <String>[
        '2026-11-11',
        '2026-11-12',
        '2026-11-12',
      ]);
      expect(events.last.replacesEventId, eid('e2'));
      expect(events.first.tappedAtUtcMs, 1794560000001);
      expect(events.first.utcOffsetMinutes, -300);

      final states = await (database.select(
        database.dayStates,
      )..orderBy([(t) => OrderingTerm.asc(t.day)])).get();
      expect(
        states.map((s) => (s.day, s.done, s.latestEventId)),
        <(String, bool, String)>[
          ('2026-11-11', true, eid('e1')),
          ('2026-11-12', false, eid('e3')),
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

  test('version 2 migrates to version 8 with exactly the frozen schema, and '
      'the journal and the rows of version 1 are all still there', () async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.customStatement(
      'INSERT INTO completion_events VALUES '
      "('${eid('e1')}', 'local-a', '2026-11-12', 'devotional', 1, 1, 1794483000000, "
      '-300, NULL)',
    );
    await old.customStatement(
      'INSERT INTO day_states VALUES '
      "('local-a', '2026-11-12', 'devotional', 1, '${eid('e1')}', 1)",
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
    await verifier.migrateAndValidate(database, 8);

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
    expect((event.id, event.done), (eid('e1'), true));
    final state = (await database.select(database.dayStates).get()).single;
    expect((state.day, state.latestEventId), ('2026-11-12', eid('e1')));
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
      "'Core', 45, 1794272400000, -420, NULL, NULL, '${eid('s1-finish')}')",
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

  test('version 3 migrates to version 8 with exactly the frozen schema: a '
      'workout already in the file is as it was, and its new column is '
      'empty', () async {
    final schema = await verifier.schemaAt(3);
    final old = v3.DatabaseAtV3(schema.newConnection());
    await writeS3Workout(old, owner: 'local-a');
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 8);

    final session =
        (await database.select(database.workoutSessions).get()).single;
    expect(
      (session.id, session.ownerId, session.day, session.planDay),
      ('s1', 'local-a', '2026-11-09', 1),
    );
    expect(session.title, 'Full Body A: Back Squat');
    expect(session.startedAtUtcMs, 1794272400000);
    expect(session.finishedAtUtcMs, isNull);
    expect(session.finishEventId, eid('s1-finish'));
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
    await store.workouts.seedSession(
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
    await store.workouts.seedSession(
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

  test('an ordinary version 2 file on disk opens in this build as the app '
      'opens it, with its journal and its box, and takes a workout', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v2-start-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    final owner = await loadOrCreateLocalProfileId(folder);
    final file = databaseFileFor(folder, owner);
    final old = v2.DatabaseAtV2(NativeDatabase(file));
    await old.customStatement(
      'INSERT INTO completion_events VALUES '
      "('${eid('e1')}', '$owner', '2026-11-12', 'devotional', 1, 1, 1794483000000, "
      '-300, NULL)',
    );
    await old.customStatement(
      'INSERT INTO day_states VALUES '
      "('$owner', '2026-11-12', 'devotional', 1, '${eid('e1')}', 1)",
    );
    await old.customStatement(
      'INSERT INTO journal_entries (id, owner_id, day, created_at_utc_ms, '
      'utc_offset_minutes, body, body_format, source, prompt, '
      'edited_at_utc_ms, deleted_at_utc_ms, revision) VALUES '
      "('j1', '$owner', '2026-11-19', 1795089600000, -420, "
      "'Written before the workout tables.', 'plain-v1', 'pen', '', NULL, NULL, 1)",
    );
    await old.close();

    final store = await openLocalStoreIn(folder, background: false);
    addTearDown(store.close);
    const nov12 = LocalDate(2026, 11, 12);
    expect(
      (await store.journal.watchEntries(owner).first).single.text,
      'Written before the workout tables.',
    );
    expect(
      (await store.days.watchDay(owner, nov12).first).isDone(
        DayItems.devotional,
      ),
      isTrue,
    );
    expect(
      (await store.days.eventsFor(
        owner,
        nov12,
        DayItems.devotional,
      )).single.chainLength,
      1,
    );
    await store.workouts.seedSession(
      newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
    );
    expect((await store.workouts.watchSession(owner, nov12).first)!.id, 's1');
    await store.close();
    final check = sqlite3.open(file.path);
    addTearDown(check.close);
    expect(check.select('PRAGMA user_version').single.values.single, 8);
  });

  test(
    'a migrated file opens again and keeps its workout and events',
    () async {
      final folder = await Directory.systemTemp.createTemp('fs-s3-migrate-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });
      final owner = await loadOrCreateLocalProfileId(folder);
      final old = v1.DatabaseAtV1(
        NativeDatabase(databaseFileFor(folder, owner)),
      );
      await writeS1Rows(old, owner: owner);
      await old.close();

      final first = await openLocalStoreIn(folder, background: false);
      await first.workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
      );
      await first.close();

      final second = await openLocalStoreIn(folder, background: false);
      addTearDown(second.close);
      expect(
        (await second.workouts.watchSession(owner, nov12).first)!.id,
        's1',
      );
      expect(
        await second.days.eventsFor(owner, nov12, DayItems.devotional),
        hasLength(2),
      );
    },
  );

  /// A version 4 file with one box of [done] events in a row, e1 first,
  /// each naming the one before it.
  Future<File> version4File(Directory folder, List<bool> done) async {
    final file = File('${folder.path}${Platform.pathSeparator}db.sqlite');
    final old = v4.DatabaseAtV4(NativeDatabase(file));
    for (var i = 1; i <= done.length; i++) {
      await old
          .into(old.completionEvents)
          .insert(
            v4.CompletionEventsCompanion.insert(
              id: eid('e$i'),
              ownerId: 'local-a',
              day: '2026-12-10',
              item: 'devotional',
              done: done[i - 1] ? 1 : 0,
              counter: i,
              tappedAtUtcMs: 1794560000000 + i,
              utcOffsetMinutes: -420,
              replacesEventId: Value(i == 1 ? null : eid('e${i - 1}')),
            ),
          );
    }
    await old.close();
    return file;
  }

  test('a file updated to version 5 is not filled again when it is opened '
      'later: two events from elsewhere that replace the same one keep their '
      'links', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v5-branches-');
    addTearDown(() => folder.delete(recursive: true));
    final file = await version4File(folder, <bool>[true, false]);
    const day = LocalDate(2026, 12, 10);
    String uuid(String end) => '00000000-0000-4000-8000-00000000000$end';
    CompletionEvent branch(String end) => CompletionEvent(
      id: uuid(end),
      ownerId: 'local-a',
      day: day,
      item: DayItems.devotional,
      done: true,
      tappedAtUtc: DateTime.utc(2026, 12, 10, 12),
      utcOffset: Duration.zero,
      replacesEventId: eid('e2'),
      chainLength: 3,
    );

    var database = AppDatabase(NativeDatabase(file));
    expect(
      await DriftDayRepository(
        database,
      ).storeArrived('local-a', [branch('b'), branch('c')]),
      2,
    );
    await database.close();

    for (var launch = 0; launch < 2; launch++) {
      database = AppDatabase(NativeDatabase(file));
      final days = DriftDayRepository(database);
      final events = await days.eventsFor('local-a', day, DayItems.devotional);
      expect(
        events.map((e) => (e.id, e.chainLength, e.replacesEventId)),
        <(String, int?, String?)>[
          (eid('e1'), 1, null),
          (eid('e2'), 2, eid('e1')),
          (uuid('b'), 3, eid('e2')),
          (uuid('c'), 3, eid('e2')),
        ],
      );
      final record = await days.watchDay('local-a', day).first;
      expect(record.items[DayItems.devotional]!.latestEventId, uuid('c'));
      await database.close();
    }
  });

  test('a failure in the middle of the update to version 5 leaves the file as '
      'it was, and the next start finishes it', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v5-failure-');
    addTearDown(() => folder.delete(recursive: true));
    final file = await version4File(folder, <bool>[true, false, true]);
    // The third event refuses to be changed; the first two are done by then.
    var raw = sqlite3.open(file.path);
    raw.execute(
      'CREATE TRIGGER stop BEFORE UPDATE ON completion_events '
      "WHEN OLD.id = '${eid('e3')}' BEGIN SELECT RAISE(ABORT, 'stopped'); END",
    );
    // A link the update puts right, to see whether a change was kept.
    raw.execute(
      "UPDATE completion_events SET replaces_event_id = NULL WHERE id = '${eid('e2')}'",
    );
    raw.close();

    final failing = AppDatabase(NativeDatabase(file));
    await expectLater(
      failing.select(failing.completionEvents).get(),
      throwsA(
        predicate<Object>((error) => error.toString().contains('stopped')),
      ),
    );
    await failing.close();

    raw = sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').single.values.single, 4);
    expect(
      raw.select(
        "SELECT name FROM pragma_table_info('completion_events') "
        "WHERE name = 'chain_length'",
      ),
      isEmpty,
    );
    expect(
      raw
          .select(
            'SELECT replaces_event_id FROM completion_events ORDER BY counter',
          )
          .map((row) => row.values.single),
      <String?>[null, null, eid('e2')],
    );
    raw.execute('DROP TRIGGER stop');
    raw.close();

    final database = AppDatabase(NativeDatabase(file));
    addTearDown(database.close);
    final rows = await (database.select(
      database.completionEvents,
    )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
    expect(rows.map((r) => (r.id, r.chainLength, r.replacesEventId)), [
      (eid('e1'), 1, null),
      (eid('e2'), 2, eid('e1')),
      (eid('e3'), 3, eid('e2')),
    ]);
  });

  test('version 4 migrates to version 8 with exactly the frozen schema, and '
      'each event is linked to the one before it in its box and one longer, '
      'with two items written in turn and old links missing or stale (S4a '
      'slice 3)', () async {
    final schema = await verifier.schemaAt(4);
    final old = v4.DatabaseAtV4(schema.newConnection());
    Future<void> event(
      String id,
      String item,
      int counter, {
      required bool done,
      String? replaces,
      String day = '2026-12-10',
      String owner = 'local-a',
    }) => old
        .into(old.completionEvents)
        .insert(
          v4.CompletionEventsCompanion.insert(
            id: id,
            ownerId: owner,
            day: day,
            item: item,
            done: done ? 1 : 0,
            counter: counter,
            tappedAtUtcMs: 1794560000000 + counter,
            utcOffsetMinutes: -420,
            replacesEventId: Value(replaces),
          ),
        );
    // The devotional and the workout box, tapped in turn: the counter runs
    // across both, so it cannot be copied as a chain length.
    // The rows of one box are written out of the order of their counters
    // (d3 before d2): the order they were tapped in is the counter's, never
    // the order the rows lie in.
    await event(eid('d1'), 'devotional', 1, done: true);
    await event(eid('w1'), 'workout', 2, done: true);
    // A recheck stored before version 5 could name no event, or an older
    // one: the migration links it to the event before it in its box.
    await event(eid('d3'), 'devotional', 5, done: true);
    await event(eid('d2'), 'devotional', 3, done: false, replaces: eid('d1'));
    await event(eid('w2'), 'workout', 4, done: false, replaces: eid('w1'));
    await event(eid('d4'), 'devotional', 10, done: false, replaces: eid('d2'));
    // Another owner's events of the same day and box, their counters among
    // the first owner's: each owner's chain starts on its own.
    await event(eid('p1'), 'devotional', 8, done: true, owner: 'local-b');
    await event(eid('p2'), 'devotional', 9, done: false, owner: 'local-b');
    // Another day starts again at 1.
    await event(eid('n1'), 'devotional', 6, done: true, day: '2026-12-11');
    // A link to an event of another item on the same day does not continue
    // that box's chain.
    await event(
      eid('x1'),
      'workout',
      7,
      done: true,
      day: '2026-12-11',
      replaces: eid('n1'),
    );
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 8);

    final all = await (database.select(
      database.completionEvents,
    )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
    expect(
      all
          .where((r) => r.ownerId == 'local-b')
          .map((r) => (r.id, r.chainLength, r.replacesEventId)),
      [(eid('p1'), 1, null), (eid('p2'), 2, eid('p1'))],
    );
    final rows = all.where((r) => r.ownerId == 'local-a');
    expect(rows.map((r) => (r.id, r.chainLength)), <(String, int)>[
      (eid('d1'), 1),
      (eid('w1'), 1),
      (eid('d2'), 2),
      (eid('w2'), 2),
      (eid('d3'), 3),
      (eid('n1'), 1),
      (eid('x1'), 1),
      (eid('d4'), 4),
    ]);
    expect(rows.map((r) => (r.id, r.replacesEventId)), <(String, String?)>[
      (eid('d1'), null),
      (eid('w1'), null),
      (eid('d2'), eid('d1')),
      (eid('w2'), eid('w1')),
      (eid('d3'), eid('d2')),
      (eid('n1'), null),
      (eid('x1'), null),
      // It named d2, which skips d3: it is linked to d3.
      (eid('d4'), eid('d3')),
    ]);
  });

  test('boxes checked, cleared and checked again before version 5, their '
      'links missing or too old, show the same after the update, keep the '
      'streak, and take the next tap; so they do after a reopen', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v5-boxes-');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}${Platform.pathSeparator}db.sqlite');
    const dec9 = LocalDate(2026, 12, 9);
    const dec10 = LocalDate(2026, 12, 10);
    final old = v4.DatabaseAtV4(NativeDatabase(file));
    var counter = 0;
    Future<void> box(
      LocalDate day,
      String item,
      List<(String, bool, String?)> taps,
    ) async {
      for (final (name, done, replaces) in taps) {
        counter++;
        await old
            .into(old.completionEvents)
            .insert(
              v4.CompletionEventsCompanion.insert(
                id: eid(name),
                ownerId: 'local-a',
                day: day.iso,
                item: item,
                done: done ? 1 : 0,
                counter: counter,
                tappedAtUtcMs: 1794560000000 + counter,
                utcOffsetMinutes: -420,
                replacesEventId: Value(replaces == null ? null : eid(replaces)),
              ),
            );
      }
      final (last, done, _) = taps.last;
      await old
          .into(old.dayStates)
          .insert(
            v4.DayStatesCompanion.insert(
              ownerId: 'local-a',
              day: day.iso,
              item: item,
              done: done ? 1 : 0,
              latestEventId: eid(last),
              latestCounter: counter,
            ),
          );
    }

    // The second check names no event.
    await box(dec9, 'devotional', [
      ('a1', true, null),
      ('a2', false, 'a1'),
      ('a3', true, null),
    ]);
    // The second undo names the first check, not the second.
    await box(dec10, 'devotional', [
      ('b1', true, null),
      ('b2', false, 'b1'),
      ('b3', true, null),
      ('b4', false, 'b1'),
    ]);
    await box(dec10, 'workout', [
      ('c1', true, null),
      ('c2', false, 'c1'),
      ('c3', true, 'c1'),
    ]);
    await old.close();

    var database = AppDatabase(NativeDatabase(file));
    var days = DriftDayRepository(database);
    Future<void> expectBoxes({required bool devotional10}) async {
      final nine = await days.watchDay('local-a', dec9).first;
      final ten = await days.watchDay('local-a', dec10).first;
      expect(nine.isDone('devotional'), isTrue);
      expect(ten.isDone('devotional'), devotional10);
      expect(ten.isDone('workout'), isTrue);
      // What the streak is counted from.
      expect(await days.watchDoneByDay('local-a').first, {
        dec9: {'devotional'},
        dec10: {if (devotional10) 'devotional', 'workout'},
      });
    }

    await expectBoxes(devotional10: false);
    // What the boxes show is taken away, so that only working them out
    // again can bring it back.
    await database.delete(database.dayStates).go();
    // An event from elsewhere makes each box be worked out again from the
    // repaired links: another phone's shorter chain changes none of them.
    CompletionEvent rival(String name, LocalDate day, String item, String on) =>
        CompletionEvent(
          id: eid(name),
          ownerId: 'local-a',
          day: day,
          item: item,
          done: false,
          tappedAtUtc: DateTime.utc(2026, 12, 11),
          utcOffset: Duration.zero,
          replacesEventId: eid(on),
          chainLength: 2,
        );
    expect(
      await days.storeArrived('local-a', [
        rival('r1', dec9, 'devotional', 'a1'),
        rival('r2', dec10, 'devotional', 'b1'),
        rival('r3', dec10, 'workout', 'c1'),
      ]),
      3,
    );
    await expectBoxes(devotional10: false);

    expect(
      await days.record(
        CompletionEvent.complete(
          id: eid('b5'),
          ownerId: 'local-a',
          item: 'devotional',
          tappedAt: DateTime(2026, 12, 10, 20),
          replacesEventId: eid('b4'),
        ),
      ),
      RecordOutcome.applied,
    );
    await expectBoxes(devotional10: true);
    await database.close();

    database = AppDatabase(NativeDatabase(file));
    addTearDown(database.close);
    days = DriftDayRepository(database);
    await expectBoxes(devotional10: true);
    final last = (await days.eventsFor(
      'local-a',
      dec10,
      'devotional',
    )).singleWhere((e) => e.id == eid('b5'));
    expect((last.chainLength, last.replacesEventId), (5, eid('b4')));
    expect(
      await days.record(
        CompletionEvent.undo(
          id: eid('b6'),
          ownerId: 'local-a',
          item: 'devotional',
          day: dec10,
          completion: (await days.watchDay('local-a', dec10).first)
              .items['devotional']!,
          tappedAt: DateTime(2026, 12, 10, 21),
        ),
      ),
      RecordOutcome.applied,
    );
    await expectBoxes(devotional10: false);
  });

  /// [branched] is for a version 5 file: there `d4` asks for done, as `d3`
  /// does, and both replace `d2` (see the version 5 test).
  Future<void> writeV4Rows(
    GeneratedDatabase old, {
    bool branched = false,
  }) async {
    Future<void> event(
      String id,
      String item,
      int counter, {
      required bool done,
      String? replaces,
      String day = '2026-12-10',
      int? tappedAt,
    }) => old.customStatement(
      'INSERT INTO completion_events (id, owner_id, day, item, done, counter, '
      'tapped_at_utc_ms, utc_offset_minutes, replaces_event_id) VALUES '
      "('${eid(id)}', 'local-a', '$day', '$item', ${done ? 1 : 0}, $counter, "
      '${tappedAt ?? 1794560000000 + counter}, -420, '
      "${replaces == null ? 'NULL' : "'${eid(replaces)}'"})",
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
    await event('d4', 'devotional', 8, done: branched, replaces: 'd2');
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
    // The finish of workout s1, by the id the workout keeps.
    await event(
      's1-finish',
      'workout',
      9,
      done: true,
      day: '2026-11-11',
      tappedAt: 1794503000000,
    );
    for (final (day, item, done, latest, counter)
        in <(String, String, bool, String, int)>[
          ('2026-12-10', 'devotional', branched, 'd4', 8),
          ('2026-12-10', 'workout', false, 'w2', 4),
          ('2026-12-11', 'devotional', true, 'n1', 6),
          ('2026-12-11', 'workout', true, 'x1', 7),
          ('2026-11-11', 'workout', true, 's1-finish', 9),
        ]) {
      await old.customStatement(
        'INSERT INTO day_states (owner_id, day, item, done, latest_event_id, '
        "latest_counter) VALUES ('local-a', '$day', '$item', ${done ? 1 : 0}, "
        "'${eid(latest)}', $counter)",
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
        "${finished ? '-420' : 'NULL'}, '${eid('$id-finish')}')",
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
    ('s1-finish', 1, null),
  ];

  Future<void> setChains(
    GeneratedDatabase database,
    List<(String, int, String?)> chains,
  ) async {
    for (final (id, chain, replaces) in chains) {
      await database.customStatement(
        'UPDATE completion_events SET chain_length = $chain, '
        "replaces_event_id = ${replaces == null ? 'NULL' : "'${eid(replaces)}'"} "
        "WHERE id = '${eid(id)}'",
      );
    }
  }

  /// What a file at version 8 must hold after [writeV4Rows], whichever way
  /// it got there: every count, the events' chain lengths and links as
  /// [chains] says, the day states as they were, and slice 4's send states,
  /// plan marks and kept workouts, with every exercise and set linked and
  /// logged as before.
  Future<void> expectV4RowsAfterUpgrade(
    AppDatabase database, {
    List<(String, int, String?)> chains = builtByStep5,
    String eventSendState = 'pending',
    bool branched = false,
  }) async {
    final events = await (database.select(
      database.completionEvents,
    )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
    expect(
      events.map((r) => (r.id, r.chainLength, r.replacesEventId)),
      <(String, int, String?)>[
        for (final (id, chain, replaces) in chains)
          (eid(id), chain, replaces == null ? null : eid(replaces)),
      ],
    );
    // The finish of s1 is the event it was, whole.
    final finish = events.singleWhere((e) => e.id == eid('s1-finish'));
    expect(
      (finish.ownerId, finish.day, finish.item, finish.done, finish.counter),
      ('local-a', '2026-11-11', 'workout', true, 9),
    );
    // At the moment and in the time zone the workout says it was finished.
    expect(
      (finish.tappedAtUtcMs, finish.utcOffsetMinutes),
      (1794503000000, -420),
    );
    expect(events.map((r) => r.sendState).toSet(), {eventSendState});
    final states = await (database.select(
      database.dayStates,
    )..orderBy([(t) => OrderingTerm.asc(t.latestCounter)])).get();
    expect(
      states.map((s) => (s.day, s.item, s.done, s.latestEventId)),
      <(String, String, bool, String)>[
        ('2026-12-10', 'workout', false, eid('w2')),
        ('2026-12-11', 'devotional', true, eid('n1')),
        ('2026-12-11', 'workout', true, eid('x1')),
        ('2026-12-10', 'devotional', branched, eid('d4')),
        ('2026-11-11', 'workout', true, eid('s1-finish')),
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
          eid('s1-finish'),
          '0,1',
        ),
        ('s2', '2026-11-12', 1794500000000, null, null, eid('s2-finish'), null),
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
      "-420, '${eid('s3-finish')}')",
    );
    expect(await database.select(database.workoutSessions).get(), hasLength(3));
  }

  Future<int> userVersion(AppDatabase database) async =>
      (await database.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version');

  test('version 4 migrates to version 8 with exactly the frozen schema, '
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
    await verifier.migrateAndValidate(database, 8);
    await expectV4RowsAfterUpgrade(database);
    await expectStep6Marks(database);
  });

  test("a version 5 file, as slice 3 leaves it, migrates to version 8 with "
      'exactly the frozen schema: chain lengths and links stay as version 5 '
      'had them, even a branch that the step from 4 to 5 would not build, '
      'and the send states are added', () async {
    final schema = await verifier.schemaAt(5);
    final old = v5.DatabaseAtV5(schema.newConnection());
    await writeV4Rows(old, branched: true);
    // A valid version 5 history that differs from the counter's order: d3
    // and d4 each replace d2 and ask for done (one arrived from elsewhere, as
    // R2 allows), both with chain length 3.
    final branched = <(String, int, String?)>[
      ('d1', 1, null),
      ('w1', 1, null),
      ('d2', 2, 'd1'),
      ('w2', 2, 'w1'),
      ('d3', 3, 'd2'),
      ('n1', 1, null),
      ('x1', 1, null),
      ('d4', 3, 'd2'),
      ('s1-finish', 1, null),
    ];
    await setChains(old, branched);
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, 8);
    await expectV4RowsAfterUpgrade(database, chains: branched, branched: true);
    await expectStep6Marks(database);

    // R2 finds every event of the box in order, with d4 the one that counts,
    // and goes on from there when one that replaces d3 arrives.
    final days = DriftDayRepository(database);
    const dec10 = LocalDate(2026, 12, 10);
    final held = await days.eventsFor('local-a', dec10, 'devotional');
    expect(
      standingsOf(held, (id) => held.where((e) => e.id == id).firstOrNull),
      <String, EventStanding>{
        for (final id in <String>['d1', 'd2', 'd3', 'd4'])
          eid(id): EventStanding.confirmed,
      },
    );
    CompletionEvent next(String id, String replaces, int chain, bool done) =>
        CompletionEvent(
          id: eid(id),
          ownerId: 'local-a',
          day: dec10,
          item: 'devotional',
          done: done,
          tappedAtUtc: DateTime.utc(2026, 12, 10, 21),
          utcOffset: const Duration(hours: -7),
          replacesEventId: eid(replaces),
          chainLength: chain,
        );
    // One more child of d2, of a lower id than d4: d4 still counts.
    await days.storeArrived('local-a', [next('d0', 'd2', 3, true)]);
    Future<DayStateRow> box() =>
        (database.select(database.dayStates)..where(
              (t) => t.day.equals('2026-12-10') & t.item.equals('devotional'),
            ))
            .getSingle();
    expect((await box()).latestEventId, eid('d4'));
    await days.storeArrived('local-a', [next('d5', 'd3', 4, false)]);
    expect((await box()).latestEventId, eid('d5'));
    expect((await box()).done, isFalse);
  });

  test('an update to version 5 that was cut off after its step and before '
      'its number was recorded opens again with the same chain lengths, '
      'links and day states, and goes on to version 8', () async {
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
    await expectV4RowsAfterUpgrade(database);
    await expectStep6Marks(database);
    expect(await userVersion(database), 8);
  });

  test(
    'migration from version 6 preserves every existing set as a working set',
    () async {
      final schema = await verifier.schemaAt(6);
      final old = v6.DatabaseAtV6(schema.newConnection());
      await writeV4Rows(old);
      await old.close();
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 8);
      final sets = await database.select(database.workoutSets).get();
      expect(
        sets.map((s) => (s.id, s.isWarmUp, s.reps, s.weightLb)),
        unorderedEquals([
          ('s1-e0-s0', false, 5, 135.0),
          ('s2-e0-s0', false, 5, 135.0),
        ]),
      );
    },
  );

  test('version 7 gains the lift note table and keeps its warm-ups', () async {
    final schema = await verifier.schemaAt(7);
    final old = v7.DatabaseAtV7(schema.newConnection());
    await writeV4Rows(old);
    await old.customStatement(
      "UPDATE workout_sets SET is_warm_up = 1 WHERE id = 's1-e0-s0'",
    );
    await old.close();
    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, 8);
    expect(await database.select(database.liftNotes).get(), isEmpty);
    expect(
      (await database.select(database.workoutSets).get()).map(
        (set) => (set.id, set.isWarmUp, set.reps, set.weightLb),
      ),
      unorderedEquals([
        ('s1-e0-s0', true, 5, 135.0),
        ('s2-e0-s0', false, 5, 135.0),
      ]),
    );
  });

  test(
    'a retry of the version 8 step preserves an existing lift note',
    () async {
      final folder = await Directory.systemTemp.createTemp('fs-v8-cutoff-');
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}${Platform.pathSeparator}db.sqlite');
      final database = AppDatabase(NativeDatabase(file));
      // The table was created but the new version number was never recorded.
      await database.customStatement(
        'INSERT INTO lift_notes (owner_id, movement_id, session_id, '
        'session_started_at_utc_ms, change_id, body) VALUES (?, ?, ?, ?, ?, ?)',
        ['local-a', 'Back Squat', 's1', 1794500000000, 'c1', 'Rack at four'],
      );
      await database.customStatement('PRAGMA user_version = 7');
      await database.close();

      final reopened = AppDatabase(NativeDatabase(file));
      addTearDown(reopened.close);
      expect(await userVersion(reopened), 8);
      final note = await reopened.select(reopened.liftNotes).getSingle();
      expect(
        (note.ownerId, note.movementId, note.body.value),
        ('local-a', 'Back Squat', 'Rack at four'),
      );
    },
  );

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
    expect(await userVersion(database), 8);
    await expectV4RowsAfterUpgrade(database, eventSendState: 'uploaded');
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

  test('a version 5 file whose update was cut off before its number was '
      'recorded opens again with the same chain lengths and links', () async {
    final folder = await Directory.systemTemp.createTemp('fs-v5-cutoff-');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}${Platform.pathSeparator}db.sqlite');
    var database = AppDatabase(NativeDatabase(file));
    await database
        .into(database.completionEvents)
        .insert(
          CompletionEventsCompanion.insert(
            id: eid('a1'),
            ownerId: 'local-a',
            day: '2026-12-10',
            item: 'devotional',
            done: true,
            counter: 1,
            tappedAtUtcMs: 1794560000000,
            utcOffsetMinutes: -420,
          ),
        );
    await database
        .into(database.completionEvents)
        .insert(
          CompletionEventsCompanion.insert(
            id: eid('a2'),
            ownerId: 'local-a',
            day: '2026-12-10',
            item: 'devotional',
            done: false,
            counter: 2,
            tappedAtUtcMs: 1794560000001,
            utcOffsetMinutes: -420,
            replacesEventId: Value(eid('a1')),
            chainLength: const Value(2),
          ),
        );
    // The step ran, but the new number was not recorded.
    await database.customStatement('PRAGMA user_version = 4');
    await database.close();

    database = AppDatabase(NativeDatabase(file));
    addTearDown(database.close);
    final rows = await (database.select(
      database.completionEvents,
    )..orderBy([(t) => OrderingTerm.asc(t.counter)])).get();
    expect(rows.map((r) => (r.id, r.chainLength, r.replacesEventId)), [
      (eid('a1'), 1, null),
      (eid('a2'), 2, eid('a1')),
    ]);
    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 8);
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
