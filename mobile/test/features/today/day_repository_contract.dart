import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';

import '../../support/event_ids.dart';

const String ownerA = 'local-a';
const String ownerB = 'local-b';
const String devotional = DayItems.devotional;

const LocalDate nov11 = LocalDate(2026, 11, 11);
const LocalDate nov12 = LocalDate(2026, 11, 12);
const LocalDate nov13 = LocalDate(2026, 11, 13);

/// A completion of the devotional, tapped at [at].
CompletionEvent amen(
  String id,
  DateTime at, {
  String owner = ownerA,
  String? replaces,
}) => CompletionEvent.complete(
  id: id,
  ownerId: owner,
  item: devotional,
  tappedAt: at,
  replacesEventId: replaces,
);

/// An undo of whatever currently has the devotional checked on [day],
/// tapped at [at], which may be on another day.
Future<CompletionEvent> undoOf(
  DayRepository repository,
  String id,
  LocalDate day,
  DateTime at, {
  String owner = ownerA,
}) async {
  final record = await repository.watchDay(owner, day).first;
  return CompletionEvent.undo(
    id: id,
    ownerId: owner,
    item: devotional,
    day: record.day,
    completion: record.items[devotional]!,
    tappedAt: at,
  );
}

/// The rules every store of the day's boxes must follow. Run against the
/// Drift store and the in-memory one, so the two cannot drift apart.
void dayRepositoryContract(Future<DayRepository> Function() create) {
  late DayRepository repository;

  setUp(() async => repository = await create());

  Future<DayRecord> day(LocalDate date, {String owner = ownerA}) =>
      repository.watchDay(owner, date).first;

  test('a day nobody has touched has no box done', () async {
    final record = await day(nov12);

    expect(record.day, nov12);
    expect(record.ownerId, ownerA);
    expect(record.isDone(devotional), isFalse);
    expect(record.items, isEmpty);
  });

  test('a completion checks the box on the day of the tap', () async {
    final outcome = await repository.record(
      amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)),
    );

    expect(outcome, RecordOutcome.applied);
    final record = await day(nov12);
    expect(record.isDone(devotional), isTrue);
    expect(record.items[devotional]!.latestEventId, eid('e1'));
  });

  test('watchDay sends the new state after each change', () async {
    final states = <bool>[];
    final subscription = repository
        .watchDay(ownerA, nov12)
        .listen((record) => states.add(record.isDone(devotional)));
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)));
    await pumpEventQueue();
    await repository.record(
      await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 6, 31)),
    );
    await pumpEventQueue();

    expect(states, <bool>[false, true, false]);
  });

  test(
    'replaying the same event id leaves exactly one completion (P05 acceptance 2)',
    () async {
      final event = amen(eid('e1'), DateTime(2026, 11, 12, 6, 30));

      expect(await repository.record(event), RecordOutcome.applied);
      expect(await repository.record(event), RecordOutcome.duplicate);
      expect(await repository.record(event), RecordOutcome.duplicate);

      final events = await repository.eventsFor(ownerA, nov12, devotional);
      expect(events.map((e) => e.id), <String>[eid('e1')]);
      expect((await day(nov12)).isDone(devotional), isTrue);
    },
  );

  test('a replayed completion does not re-check a box undone since', () async {
    final first = amen(eid('e1'), DateTime(2026, 11, 12, 6, 30));
    await repository.record(first);
    await repository.record(
      await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 6, 40)),
    );

    expect(await repository.record(first), RecordOutcome.duplicate);

    expect((await day(nov12)).isDone(devotional), isFalse);
    expect(await repository.eventsFor(ownerA, nov12, devotional), hasLength(2));
  });

  test(
    'a second tap for the state the box already has stores nothing',
    () async {
      await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)));

      final outcome = await repository.record(
        amen(eid('e2'), DateTime(2026, 11, 12, 6, 30, 1)),
      );

      expect(outcome, RecordOutcome.alreadyInState);
      final events = await repository.eventsFor(ownerA, nov12, devotional);
      expect(events.map((e) => e.id), <String>[eid('e1')]);
      expect((await day(nov12)).isDone(devotional), isTrue);
    },
  );

  test('two taps one after the other, the second not waiting for the '
      'first: one takes effect, for a completion and for an undo', () async {
    final done = await Future.wait(<Future<RecordOutcome>>[
      repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30))),
      repository.record(amen(eid('e2'), DateTime(2026, 11, 12, 6, 30))),
    ]);
    expect(done, <RecordOutcome>[
      RecordOutcome.applied,
      RecordOutcome.alreadyInState,
    ]);
    expect((await day(nov12)).items[devotional]!.latestEventId, eid('e1'));

    final first = await undoOf(
      repository,
      eid('e3'),
      nov12,
      DateTime(2026, 11, 12, 7),
    );
    final second = await undoOf(
      repository,
      eid('e4'),
      nov12,
      DateTime(2026, 11, 12, 7),
    );
    final undone = await Future.wait(<Future<RecordOutcome>>[
      repository.record(first),
      repository.record(second),
    ]);
    expect(undone, <RecordOutcome>[
      RecordOutcome.applied,
      RecordOutcome.alreadyInState,
    ]);
    final record = await day(nov12);
    expect(record.isDone(devotional), isFalse);
    expect(record.items[devotional]!.latestEventId, eid('e3'));
    final events = await repository.eventsFor(ownerA, nov12, devotional);
    expect(events.map((e) => e.id), <String>[eid('e1'), eid('e3')]);
  });

  test('complete, undo, complete again keeps all three events', () async {
    await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)));
    await repository.record(
      await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 6, 40)),
    );
    final afterUndo = await day(nov12);
    await repository.record(
      amen(
        eid('e3'),
        DateTime(2026, 11, 12, 7),
        replaces: afterUndo.items[devotional]!.latestEventId,
      ),
    );

    final events = await repository.eventsFor(ownerA, nov12, devotional);
    expect(events.map((e) => e.id), <String>[eid('e1'), eid('e2'), eid('e3')]);
    expect(events.map((e) => e.done), <bool>[true, false, true]);
    expect(events.map((e) => e.replacesEventId), <String?>[
      null,
      eid('e1'),
      eid('e2'),
    ]);
    final record = await day(nov12);
    expect(record.isDone(devotional), isTrue);
    expect(record.items[devotional]!.latestEventId, eid('e3'));
  });

  test('each stored event gets the next counter', () async {
    await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)));
    final first = (await day(nov12)).items[devotional]!.latestCounter;
    await repository.record(
      await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 6, 40)),
    );
    final second = (await day(nov12)).items[devotional]!.latestCounter;
    await repository.record(amen(eid('e3'), DateTime(2026, 11, 13, 6)));
    final third = (await day(nov13)).items[devotional]!.latestCounter;

    expect(second, first + 1);
    expect(third, second + 1);
  });

  group('undo after the clock has moved to another day (S1 board row)', () {
    for (final (label, undoTime, otherDay) in <(String, DateTime, LocalDate)>[
      ('back a day', DateTime(2026, 11, 11, 9), nov11),
      ('forward a day', DateTime(2026, 11, 13, 9), nov13),
    ]) {
      test(
        '$label: the box clears on the day the completion was recorded',
        () async {
          await repository.record(
            amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)),
          );

          final undo = await undoOf(repository, eid('e2'), nov12, undoTime);
          expect(await repository.record(undo), RecordOutcome.applied);

          // The completion's day is cleared, although the tap was on another.
          expect((await day(nov12)).isDone(devotional), isFalse);
          // The day the clock says is untouched: nothing was filed under it.
          expect((await day(otherDay)).items, isEmpty);
          expect(
            await repository.eventsFor(ownerA, otherDay, devotional),
            isEmpty,
          );
          final events = await repository.eventsFor(ownerA, nov12, devotional);
          expect(events.map((e) => e.id), <String>[eid('e1'), eid('e2')]);
          expect(events.last.day, nov12);
          expect(events.last.replacesEventId, eid('e1'));
        },
      );
    }
  });

  test(
    'an undo takes effect also when the phone\'s clock has gone back',
    () async {
      await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 10)));

      // The clock was moved back an hour before the undo: its tap time is
      // earlier than the completion's, and it must still win.
      await repository.record(
        await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 9)),
      );

      expect((await day(nov12)).isDone(devotional), isFalse);
    },
  );

  group(
    'the tap time comes back as the instant and offset it was stored with',
    () {
      for (final (label, instant, offset, tapDay)
          in <(String, DateTime, Duration, LocalDate)>[
            (
              'seven hours behind UTC',
              DateTime.utc(2026, 11, 12, 13, 30),
              const Duration(hours: -7),
              nov12,
            ),
            (
              'five and a half hours ahead, already the next day there',
              DateTime.utc(2026, 11, 11, 20),
              const Duration(hours: 5, minutes: 30),
              nov12,
            ),
            ('at UTC', DateTime.utc(2026, 11, 12, 6, 30), Duration.zero, nov12),
          ]) {
        test(label, () async {
          await repository.record(
            CompletionEvent(
              id: eid('e1'),
              ownerId: ownerA,
              day: nov12,
              item: devotional,
              done: true,
              tappedAtUtc: instant,
              utcOffset: offset,
            ),
          );

          final stored = (await repository.eventsFor(
            ownerA,
            nov12,
            devotional,
          )).single;
          // The instant is the same instant: not moved by the offset.
          expect(stored.tappedAtUtc.isUtc, isTrue);
          expect(stored.tappedAtUtc, instant);
          expect(
            stored.tappedAtUtc.millisecondsSinceEpoch,
            instant.millisecondsSinceEpoch,
          );
          // The offset is kept beside it, not folded in and not lost.
          expect(stored.utcOffset, offset);
          // Together they give the day the phone showed at the tap.
          expect(stored.tapLocalDate, tapDay);
        });
      }

      test('a completion made from a local time keeps that instant', () async {
        final local = DateTime(2026, 11, 12, 6, 30);
        await repository.record(amen(eid('e1'), local));

        final stored = (await repository.eventsFor(
          ownerA,
          nov12,
          devotional,
        )).single;
        expect(stored.tappedAtUtc, local.toUtc());
        expect(stored.utcOffset, local.timeZoneOffset);
        expect(stored.tapLocalDate, nov12);
        expect(stored.day, nov12);
      });
    },
  );

  test('another owner and another day see nothing', () async {
    await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6, 30)));

    expect((await day(nov12, owner: ownerB)).items, isEmpty);
    expect((await day(nov13)).items, isEmpty);
    expect(await repository.eventsFor(ownerB, nov12, devotional), isEmpty);
  });

  test('watchDoneByDay lists the days that have a done box', () async {
    await repository.record(amen(eid('e1'), DateTime(2026, 11, 11, 6)));
    await repository.record(amen(eid('e2'), DateTime(2026, 11, 12, 6)));
    await repository.record(
      amen(eid('e3'), DateTime(2026, 11, 13, 6), owner: ownerB),
    );

    expect(await repository.watchDoneByDay(ownerA).first, {
      nov11: {devotional},
      nov12: {devotional},
    });

    await repository.record(
      await undoOf(repository, eid('e4'), nov11, DateTime(2026, 11, 12, 7)),
    );

    expect(await repository.watchDoneByDay(ownerA).first, {
      nov12: {devotional},
    });
  });
  group('rule R2 on the phone (S4a slice 3)', () {
    String uuid(String short) =>
        '00000000-0000-4000-8000-${short.padLeft(12, '0')}';

    /// An event from another phone, as the download will hand it over.
    CompletionEvent arrived(
      String short,
      int chain,
      bool done, {
      String? replaces,
      LocalDate on = nov12,
      String item = devotional,
      String owner = ownerA,
    }) => CompletionEvent(
      id: uuid(short),
      ownerId: owner,
      day: on,
      item: item,
      done: done,
      tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
      utcOffset: const Duration(hours: -7),
      replacesEventId: replaces == null ? null : uuid(replaces),
      chainLength: chain,
    );

    test('a tap stores its chain length: 1 first, then one more than the '
        'event it replaces', () async {
      await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6)));
      await repository.record(
        await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 7)),
      );
      await repository.record(amen(eid('e3'), DateTime(2026, 11, 12, 8)));
      final events = await repository.eventsFor(ownerA, nov12, devotional);
      expect(events.map((e) => e.chainLength), <int>[1, 2, 3]);
      // A completion that named nothing replaces the event that set the box.
      expect(events.last.replacesEventId, eid('e2'));
      expect((await day(nov12)).isDone(devotional), isTrue);
    });

    // What a store shows of R2 is the box, not an event's standing: it
    // keeps none. That the early event is provisional, and not rejected, is
    // proved where the standing is worked out, in `rule_r2_test.dart`.
    test(
      'an event that arrives before the one it replaces is held and '
      'changes no box; once that one arrives, the box follows both',
      () async {
        expect(
          await repository.storeArrived(ownerA, [
            arrived('b', 2, false, replaces: 'a'),
          ]),
          1,
        );
        expect((await day(nov12)).items, isEmpty);
        // Held all the same, for the day the one it names comes.
        expect(
          (await repository.eventsFor(
            ownerA,
            nov12,
            devotional,
          )).map((e) => e.id),
          <String>[uuid('b')],
        );

        await repository.storeArrived(ownerA, [arrived('a', 1, true)]);
        final record = await day(nov12);
        expect(record.isDone(devotional), isFalse);
        expect(record.items[devotional]!.latestEventId, uuid('b'));
      },
    );

    test('an event of another date or item that names a late arrival: what '
        'its box shows is the same before and after that arrival comes (H4; '
        'that the box is worked out again shows nothing here)', () async {
      // The workout box of Nov 13 names an event not held yet.
      await repository.storeArrived(ownerA, [
        arrived('c1', 2, false, replaces: 'a', on: nov13, item: 'workout'),
        arrived('c0', 1, true, on: nov13, item: 'workout'),
      ]);
      expect((await day(nov13)).isDone('workout'), isTrue);

      // The event it names arrives, in another box: C1 is rejected, and the
      // workout box keeps its own first event.
      await repository.storeArrived(ownerA, [arrived('a', 1, true)]);
      final record = await day(nov13);
      expect(record.isDone('workout'), isTrue);
      expect(record.items['workout']!.latestEventId, uuid('c0'));
      expect((await day(nov12)).isDone(devotional), isTrue);
    });

    test('a batch in reverse order settles as a whole, and sent again '
        'changes nothing', () async {
      final events = [
        arrived('a', 1, true),
        arrived('b', 2, false, replaces: 'a'),
        arrived('c', 2, false, replaces: 'a'),
        arrived('d', 3, true, replaces: 'c'),
      ];
      await repository.storeArrived(ownerA, events.reversed.toList());
      final record = await day(nov12);
      expect(record.isDone(devotional), isTrue);
      expect(record.items[devotional]!.latestEventId, uuid('d'));
      // Storing them again changes nothing.
      expect(await repository.storeArrived(ownerA, events), 0);
      expect(await day(nov12), record);
    });

    test('the four events of the architecture page\'s example, one at a time '
        'in each of the 24 orders: the same answer on the way for the same '
        'events held, and D, done, at the end', () async {
      final events = <String, CompletionEvent>{
        'a': arrived('a', 1, true),
        'b': arrived('b', 2, false, replaces: 'a'),
        'c': arrived('c', 2, false, replaces: 'a'),
        'd': arrived('d', 3, true, replaces: 'b'),
      };
      Iterable<List<String>> orders(List<String> left) sync* {
        if (left.isEmpty) yield <String>[];
        for (final first in left) {
          for (final rest in orders(left.where((id) => id != first).toList())) {
            yield <String>[first, ...rest];
          }
        }
      }

      /// The winner by hand: without A everything waits; D needs B; of B
      /// and C the id that sorts last.
      String? expected(Set<String> held) => !held.contains('a')
          ? null
          : held.containsAll(<String>{'b', 'd'})
          ? 'd'
          : held.contains('c')
          ? 'c'
          : held.contains('b')
          ? 'b'
          : 'a';

      final all = orders(events.keys.toList()).toList();
      expect(all, hasLength(24));
      for (final order in all) {
        final phone = await create();
        final held = <String>{};
        for (final id in order) {
          expect(await phone.storeArrived(ownerA, [events[id]!]), 1);
          held.add(id);
          final box =
              (await phone.watchDay(ownerA, nov12).first).items[devotional];
          final winner = expected(held);
          final reason = '$order, holding $held';
          expect(
            box?.latestEventId,
            winner == null ? null : uuid(winner),
            reason: reason,
          );
          expect(
            box?.done ?? false,
            winner == 'a' || winner == 'd',
            reason: reason,
          );
        }
      }
    });

    test('an event stored last, with the highest counter, does not win over '
        'a longer chain', () async {
      await repository.storeArrived(ownerA, [
        arrived('a', 1, true),
        arrived('b', 2, false, replaces: 'a'),
        arrived('c', 3, true, replaces: 'b'),
      ]);
      final before = await day(nov12);
      await repository.storeArrived(ownerA, [
        arrived('f', 2, false, replaces: 'a'),
      ]);
      expect(
        (await repository.eventsFor(ownerA, nov12, devotional)).last.id,
        uuid('f'),
      );
      expect(before.items[devotional]!.latestEventId, uuid('c'));
      expect(await day(nov12), before);
    });

    test('a forged chain length, and what replaces it, change nothing: the '
        'box keeps the event before it', () async {
      expect(
        await repository.storeArrived(ownerA, [
          arrived('a', 1, true),
          arrived('b', 5, false, replaces: 'a'),
          arrived('c', 6, true, replaces: 'b'),
        ]),
        3,
      );
      final record = await day(nov12);
      expect(record.isDone(devotional), isTrue);
      expect(record.items[devotional]!.latestEventId, uuid('a'));
    });

    test('a tap on this phone after events from elsewhere wins here', () async {
      await repository.storeArrived(ownerA, [
        arrived('a', 1, true),
        arrived('b', 2, false, replaces: 'a'),
      ]);
      await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 9)));
      final events = await repository.eventsFor(ownerA, nov12, devotional);
      expect(events.last.chainLength, 3);
      expect(events.last.replacesEventId, uuid('b'));
      expect((await day(nov12)).isDone(devotional), isTrue);
    });

    test('an event from elsewhere whose id is not a lowercase UUID is not '
        'stored: it counts for nothing', () async {
      final bad = CompletionEvent(
        id: uuid('a').toUpperCase(),
        ownerId: ownerA,
        day: nov12,
        item: devotional,
        done: true,
        tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
        utcOffset: Duration.zero,
        chainLength: 1,
      );
      expect(await repository.storeArrived(ownerA, [bad]), 0);
      expect(await repository.eventsFor(ownerA, nov12, devotional), isEmpty);
      expect((await day(nov12)).items, isEmpty);
    });

    test(
      'a tap whose id is not a lowercase UUID fails and stores nothing',
      () async {
        await expectLater(
          repository.record(amen('e1', DateTime(2026, 11, 12, 6))),
          throwsArgumentError,
        );
        expect(await repository.eventsFor(ownerA, nov12, devotional), isEmpty);
        expect((await day(nov12)).items, isEmpty);
      },
    );

    test('an undo prepared against an older state still takes effect: it '
        'replaces the event that sets the box when it is written', () async {
      await repository.record(amen(eid('e1'), DateTime(2026, 11, 12, 6)));
      // Prepared now, against e1.
      final staleUndo = await undoOf(
        repository,
        eid('e9'),
        nov12,
        DateTime(2026, 11, 12, 9),
      );
      await repository.record(
        await undoOf(repository, eid('e2'), nov12, DateTime(2026, 11, 12, 7)),
      );
      await repository.record(amen(eid('e3'), DateTime(2026, 11, 12, 8)));
      expect((await day(nov12)).isDone(devotional), isTrue);

      expect(await repository.record(staleUndo), RecordOutcome.applied);
      expect((await day(nov12)).isDone(devotional), isFalse);
      final events = await repository.eventsFor(ownerA, nov12, devotional);
      expect(events.last.replacesEventId, eid('e3'));
      expect(events.last.chainLength, 4);
    });

    test('a batch with an event missing its chain length stores nothing; the '
        'same batch sent right stores all of it', () async {
      final missing = CompletionEvent(
        id: uuid('b'),
        ownerId: ownerA,
        day: nov12,
        item: devotional,
        done: false,
        tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
        utcOffset: Duration.zero,
        replacesEventId: uuid('a'),
      );
      await expectLater(
        repository.storeArrived(ownerA, [arrived('a', 1, true), missing]),
        throwsArgumentError,
      );
      expect(await repository.eventsFor(ownerA, nov12, devotional), isEmpty);
      expect((await day(nov12)).items, isEmpty);

      // The same batch sent right is stored whole, as one batch, and the
      // failed one left the order of events where it was.
      final fixed = arrived('b', 2, false, replaces: 'a');
      expect(
        await repository.storeArrived(ownerA, [arrived('a', 1, true), fixed]),
        2,
      );
      expect((await day(nov12)).isDone(devotional), isFalse);
      expect(
        (await day(nov12)).items[devotional]!.latestCounter,
        2,
        reason: 'the failed batch took no place in the order of events',
      );
    });

    test('an entry of the caller\'s list swapped after the call is not '
        'stored: the batch checked is the batch stored', () async {
      final batch = <CompletionEvent>[arrived('a', 1, true)];
      final storing = repository.storeArrived(ownerA, batch);
      // The caller changes its own list while the store is at work.
      batch[0] = arrived('e', 1, true, owner: ownerB);
      expect(await storing, 1);
      expect(
        (await repository.eventsFor(
          ownerA,
          nov12,
          devotional,
        )).map((e) => e.id),
        <String>[uuid('a')],
      );
      expect(await repository.eventsFor(ownerB, nov12, devotional), isEmpty);
    });

    test('a batch that holds an event of another owner is refused whole, and '
        'nothing of it is stored for either owner', () async {
      await expectLater(
        repository.storeArrived(ownerA, [
          arrived('a', 1, true),
          arrived('e', 1, true, owner: ownerB),
        ]),
        throwsArgumentError,
      );
      expect(await repository.eventsFor(ownerA, nov12, devotional), isEmpty);
      expect(await repository.eventsFor(ownerB, nov12, devotional), isEmpty);
      await expectLater(
        repository.storeArrived(ownerA, [arrived('f', 1, true, owner: ownerB)]),
        throwsArgumentError,
      );
      expect(await repository.eventsFor(ownerB, nov12, devotional), isEmpty);
    });

    test('an event already held, sent again without its chain length, '
        'changes nothing', () async {
      await repository.storeArrived(ownerA, [arrived('a', 1, true)]);
      final again = CompletionEvent(
        id: uuid('a'),
        ownerId: ownerA,
        day: nov12,
        item: devotional,
        done: true,
        tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
        utcOffset: Duration.zero,
      );
      final before = await day(nov12);
      expect(await repository.storeArrived(ownerA, [again]), 0);
      expect(await day(nov12), before);
      final held = (await repository.eventsFor(
        ownerA,
        nov12,
        devotional,
      )).single;
      expect(
        (held.id, held.done, held.chainLength, held.replacesEventId),
        (uuid('a'), true, 1, null),
      );
      expect(held.tappedAtUtc, DateTime.utc(2026, 11, 12, 13));
      expect(held.utcOffset, const Duration(hours: -7));
    });

    test('a chain that arrives one event at a time, last first, ends as it '
        'does when it arrives whole on another phone', () async {
      final other = await create();
      final events = [
        arrived('a', 1, true),
        arrived('b', 2, false, replaces: 'a'),
        arrived('c', 3, true, replaces: 'b'),
        arrived('d', 4, false, replaces: 'c'),
      ];
      for (final event in events.reversed) {
        await repository.storeArrived(ownerA, [event]);
        if (event.id != uuid('a')) {
          expect((await day(nov12)).items, isEmpty, reason: event.id);
        }
      }
      await other.storeArrived(ownerA, events);
      final here = await day(nov12);
      final there = await other.watchDay(ownerA, nov12).first;
      expect(here.isDone(devotional), isFalse);
      expect(here.items[devotional]!.latestEventId, uuid('d'));
      expect(there.items[devotional]!.latestEventId, uuid('d'));
      expect(there.isDone(devotional), isFalse);
    });

    test('two competing branches that arrive one event at a time end as when '
        'they arrive whole on another phone', () async {
      final other = await create();
      final events = [
        arrived('a', 1, true),
        arrived('b', 2, false, replaces: 'a'),
        arrived('c', 2, false, replaces: 'a'),
        arrived('d', 3, true, replaces: 'c'),
        arrived('e', 3, true, replaces: 'b'),
      ];
      for (final i in <int>[3, 1, 4, 0, 2]) {
        await repository.storeArrived(ownerA, [events[i]]);
      }
      await other.storeArrived(ownerA, events);
      final here = (await day(nov12)).items[devotional]!;
      final there =
          (await other.watchDay(ownerA, nov12).first).items[devotional]!;
      expect(here.latestEventId, there.latestEventId);
      expect(here.latestEventId, uuid('e'));
      expect(here.done, isTrue);
    });

    test('a very long chain that arrives tip first is judged whole', () async {
      final events = <CompletionEvent>[
        for (var i = 1; i <= 3000; i++)
          arrived(
            i.toRadixString(16),
            i,
            i.isOdd,
            replaces: i == 1 ? null : (i - 1).toRadixString(16),
          ),
      ];
      expect(
        await repository.storeArrived(ownerA, events.reversed.toList()),
        3000,
      );
      final record = await day(nov12);
      expect(
        record.items[devotional]!.latestEventId,
        uuid(3000.toRadixString(16)),
      );
      expect(record.isDone(devotional), isFalse);
    });

    test('a tap whose id an event already held names as replaced is not '
        'stored, and is not called a replay', () async {
      await repository.storeArrived(ownerA, [
        arrived('a', 1, true),
        arrived('c', 3, true, replaces: 'b'),
      ]);
      final undo = await undoOf(
        repository,
        uuid('b'),
        nov12,
        DateTime(2026, 11, 12, 9),
      );
      expect(await repository.record(undo), RecordOutcome.idNamed);
      expect((await day(nov12)).isDone(devotional), isTrue);
      // Not stored: only the two that arrived are held.
      expect(
        (await repository.eventsFor(
          ownerA,
          nov12,
          devotional,
        )).map((e) => e.id),
        <String>[uuid('a'), uuid('c')],
      );
    });

    test('an event from elsewhere must carry its chain length', () async {
      await expectLater(
        repository.storeArrived(ownerA, [
          amen(uuid('a'), DateTime(2026, 11, 12, 6)),
        ]),
        throwsArgumentError,
      );
    });
  });
}
