import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';

import '../../support/event_ids.dart';
import 'day_repository_contract.dart';

void main() {
  group('MemoryDayRepository', () {
    dayRepositoryContract(() async => MemoryDayRepository());

    test('two changes in a row, the second not waiting for the first, are '
        'both told', () async {
      final days = MemoryDayRepository();
      final states = <bool>[];
      final subscription = days
          .watchDay(ownerA, nov12)
          .listen((record) => states.add(record.isDone(devotional)));
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      CompletionEvent event(String id, bool done) => CompletionEvent(
        id: id,
        ownerId: ownerA,
        day: nov12,
        item: devotional,
        done: done,
        tappedAtUtc: DateTime.utc(2026, 11, 12, 13),
        utcOffset: Duration.zero,
      );
      await Future.wait(<Future<void>>[
        days.record(event(eid('e1'), true)),
        days.record(event(eid('e2'), false)),
      ]);
      await pumpEventQueue();
      expect(states, <bool>[false, true, false]);
    });

    // H4, as for the Drift store. A box whose event names the arrival shows
    // the same before and after, so what it shows is taken away here: it is
    // back only if the box was worked out again.
    for (final (label, owner, on, item)
        in <(String, String, LocalDate, String)>[
          ('another date', ownerA, nov13, devotional),
          ('another item', ownerA, nov12, DayItems.workout),
          ('another owner', ownerB, nov12, devotional),
        ]) {
      test('a late arrival: the box of $label that names it is worked out '
          'again (H4)', () async {
        final days = MemoryDayRepository();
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
        days.forgetStatesForTest();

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

    test('says that it does not keep anything', () {
      expect(MemoryDayRepository().durable, isFalse);
    });
  });
}
