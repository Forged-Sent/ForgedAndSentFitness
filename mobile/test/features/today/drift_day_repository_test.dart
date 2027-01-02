import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';

import '../../support/event_ids.dart';
import 'day_repository_contract.dart';

/// A folder that is deleted when the test ends.
Future<Directory> temporaryFolder() async {
  final folder = await Directory.systemTemp.createTemp('fs-s1-test-');
  addTearDown(() async {
    if (await folder.exists()) await folder.delete(recursive: true);
  });
  return folder;
}

void main() {
  group('DriftDayRepository', () {
    dayRepositoryContract(() async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      return DriftDayRepository(database);
    });
  });

  // H4. A box whose event names the arrival shows the same before and after,
  // so its row is taken away here: it is back only if the box was worked
  // out again.
  for (final (label, owner, on, item) in <(String, String, LocalDate, String)>[
    ('another date', ownerA, nov13, devotional),
    ('another item', ownerA, nov12, DayItems.workout),
    ('another owner', ownerB, nov12, devotional),
  ]) {
    test('a late arrival: the box of $label that names it is worked out '
        'again (H4)', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final days = DriftDayRepository(database);
      String uuid(String short) =>
          '00000000-0000-4000-8000-${short.padLeft(12, '0')}';
      CompletionEvent event(
        String id,
        int chain,
        bool done, {
        String? replaces,
        String by = ownerA,
        LocalDate day = nov12,
        String box = devotional,
      }) => CompletionEvent(
        id: uuid(id),
        ownerId: by,
        day: day,
        item: box,
        done: done,
        tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
        utcOffset: Duration.zero,
        replacesEventId: replaces == null ? null : uuid(replaces),
        chainLength: chain,
      );
      await days.storeArrived(owner, [
        event('c0', 1, true, by: owner, day: on, box: item),
        event('c1', 2, false, replaces: 'a', by: owner, day: on, box: item),
      ]);
      // A box that names nothing of the arrival is left alone.
      await days.storeArrived(ownerA, [
        event('d0', 1, true, day: const LocalDate(2026, 11, 20)),
      ]);
      await database.delete(database.dayStates).go();

      await days.storeArrived(ownerA, [event('a', 1, true)]);
      final box = (await days.watchDay(owner, on).first).items[item];
      expect(box?.latestEventId, uuid('c0'));
      expect(box?.done, isTrue);
      expect(
        (await days.watchDay(ownerA, const LocalDate(2026, 11, 20)).first)
            .items,
        isEmpty,
      );
    });
  }

  test('a tap waits to be sent; an event that came from the server does not '
      '(S4a slice 4)', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final days = DriftDayRepository(database);
    CompletionEvent first(String id, LocalDate day) => CompletionEvent(
      id: eid(id),
      ownerId: ownerA,
      day: day,
      item: devotional,
      done: true,
      tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
      utcOffset: Duration.zero,
      chainLength: 1,
    );
    await days.record(first('tap', nov12));
    await days.storeArrived(ownerA, [first('arrived', nov13)]);

    final rows = await database.select(database.completionEvents).get();
    expect(
      <String, String>{for (final row in rows) row.id: row.sendState},
      <String, String>{eid('tap'): 'pending', eid('arrived'): 'uploaded'},
    );
  });

  test('a creed check and undo never wait to be sent; devotional and workout '
      'ones do', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final days = DriftDayRepository(database);
    const items = [DayItems.creed, DayItems.devotional, DayItems.workout];
    var number = 0;
    for (final item in items) {
      for (final done in [true, false]) {
        final outcome = await days.record(
          CompletionEvent(
            id: eid('e${++number}'),
            ownerId: ownerA,
            day: nov12,
            item: item,
            done: done,
            tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
            utcOffset: Duration.zero,
          ),
        );
        expect(outcome, RecordOutcome.applied);
      }
    }

    final rows = await database.select(database.completionEvents).get();
    expect(
      [for (final row in rows) (row.item, row.done, row.sendState)],
      unorderedEquals([
        (DayItems.creed, true, 'none'),
        (DayItems.creed, false, 'none'),
        (DayItems.devotional, true, 'pending'),
        (DayItems.devotional, false, 'pending'),
        (DayItems.workout, true, 'pending'),
        (DayItems.workout, false, 'pending'),
      ]),
    );

    final pending = await (database.select(
      database.completionEvents,
    )..where((t) => t.sendState.equals('pending'))).get();
    expect(
      [for (final row in pending) (row.item, row.done)],
      unorderedEquals([
        (DayItems.devotional, true),
        (DayItems.devotional, false),
        (DayItems.workout, true),
        (DayItems.workout, false),
      ]),
    );
  });

  group('DriftDayRepository on a real SQLite file', () {
    test(
      'complete, close the database, reopen: still complete (P05 acceptance 1)',
      () async {
        final folder = await temporaryFolder();
        final first = await openLocalStoreIn(folder, background: false);
        final ownerId = first.ownerId;
        expect(first.days.durable, isTrue);

        await first.days.record(
          amen(eid('e1'), DateTime(2026, 11, 12, 6, 30), owner: ownerId),
        );
        await first.close();

        final reopened = await openLocalStoreIn(folder, background: false);
        addTearDown(reopened.close);

        expect(reopened.ownerId, ownerId);
        final record = await reopened.days.watchDay(ownerId, nov12).first;
        expect(record.isDone(devotional), isTrue);
        expect(
          await reopened.days.eventsFor(ownerId, nov12, devotional),
          hasLength(1),
        );
        expect(await reopened.days.watchDoneByDay(ownerId).first, {
          nov12: {devotional},
        });
      },
    );

    test('replaying an event after a reopen still stores it once', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final event = amen(
        eid('e1'),
        DateTime(2026, 11, 12, 6, 30),
        owner: first.ownerId,
      );
      await first.days.record(event);
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      expect(await reopened.days.record(event), RecordOutcome.duplicate);
      expect(
        await reopened.days.eventsFor(reopened.ownerId, nov12, devotional),
        hasLength(1),
      );
    });

    test('the counter carries on after a reopen', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final ownerId = first.ownerId;
      await first.days.record(
        amen(eid('e1'), DateTime(2026, 11, 12, 6, 30), owner: ownerId),
      );
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      await reopened.days.record(
        amen(eid('e2'), DateTime(2026, 11, 13, 6, 30), owner: ownerId),
      );

      final one = await reopened.days.watchDay(ownerId, nov12).first;
      final two = await reopened.days.watchDay(ownerId, nov13).first;
      expect(
        two.items[devotional]!.latestCounter,
        one.items[devotional]!.latestCounter + 1,
      );
    });

    test('the event and its day state are stored together', () async {
      final folder = await temporaryFolder();
      final database = openAppDatabase(
        File('${folder.path}/together.sqlite'),
        background: false,
      );
      addTearDown(database.close);
      final repository = DriftDayRepository(database);

      await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)));

      final events = await database.select(database.completionEvents).get();
      final states = await database.select(database.dayStates).get();
      expect(events, hasLength(1));
      expect(states, hasLength(1));
      expect(states.single.latestEventId, events.single.id);
      expect(states.single.latestCounter, events.single.counter);
      expect(states.single.day, '2026-11-12');
      expect(events.single.tappedAtUtcMs, isPositive);
    });

    test(
      'if the day state cannot be written, the event is not stored either',
      () async {
        final folder = await temporaryFolder();
        final database = openAppDatabase(
          File('${folder.path}/atomic.sqlite'),
          background: false,
        );
        addTearDown(database.close);
        final repository = DriftDayRepository(database);
        // Create the schema, then make every write to day_states fail.
        await database.select(database.dayStates).get();
        await database.customStatement(
          'CREATE TRIGGER refuse_day_state BEFORE INSERT ON day_states '
          "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
        );

        await expectLater(
          repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30))),
          throwsA(anything),
        );

        expect(await database.select(database.completionEvents).get(), isEmpty);
        expect(await database.select(database.dayStates).get(), isEmpty);
      },
    );
  });

  group('the local profile (decision Q10)', () {
    final idForm = RegExp(r'^local-[0-9a-f-]{36}$');

    test('first launch makes an id; later launches reuse it', () async {
      final folder = await temporaryFolder();

      final first = await loadOrCreateLocalProfileId(folder);
      final second = await loadOrCreateLocalProfileId(folder);

      expect(first, matches(idForm));
      expect(second, first);
    });

    test(
      'two installs get different ids and different database files',
      () async {
        final a = await temporaryFolder();
        final b = await temporaryFolder();

        final idA = await loadOrCreateLocalProfileId(a);
        final idB = await loadOrCreateLocalProfileId(b);

        expect(idA, isNot(idB));
        // Each opens its own store: the file is named for the install's own
        // id, so the two names differ whatever folder they are in.
        for (final folder in [a, b]) {
          final store = await openLocalStoreIn(folder, background: false);
          addTearDown(store.close);
          await store.days.watchDay(store.ownerId, nov12).first;
        }
        expect(File('${a.path}/forged_$idA.sqlite').existsSync(), isTrue);
        expect(File('${b.path}/forged_$idB.sqlite').existsSync(), isTrue);
        expect(databaseFileFor(a, idA).path, endsWith('forged_$idA.sqlite'));
        expect(databaseFileFor(b, idB).path, endsWith('forged_$idB.sqlite'));
      },
    );

    test(
      'a damaged profile file is an error, not a fresh empty profile',
      () async {
        final folder = await temporaryFolder();
        await File('${folder.path}/local_profile_id').writeAsString('../etc');

        await expectLater(
          loadOrCreateLocalProfileId(folder),
          throwsA(isA<StateError>()),
        );
      },
    );

    test(
      'opening the store creates the profile and its database file',
      () async {
        final folder = await temporaryFolder();

        final store = await openLocalStoreIn(folder, background: false);
        addTearDown(store.close);
        await store.days.watchDay(store.ownerId, nov12).first;

        expect(store.ownerId, matches(idForm));
        expect(await databaseFileFor(folder, store.ownerId).exists(), isTrue);
      },
    );
  });
}
