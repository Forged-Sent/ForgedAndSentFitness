import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/day_repository.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

import '../../support/event_ids.dart';

const String _owner = 'local-test';
const LocalDate _sunday = LocalDate(2026, 11, 15);

/// Sunday's devotional as his other phone sent it: Amen when [done], else an
/// undo, with the chain length it carries (rule R2).
CompletionEvent _sent(
  String id,
  int chain, {
  required bool done,
  String? replaces,
}) => CompletionEvent(
  id: eid(id),
  ownerId: _owner,
  day: _sunday,
  item: DayItems.devotional,
  done: done,
  tappedAtUtc: DateTime.utc(2026, 11, 15, 9, chain),
  utcOffset: Duration.zero,
  replacesEventId: replaces == null ? null : eid(replaces),
  chainLength: chain,
);

void main() {
  for (final (name, open) in <(String, Future<DayRepository> Function())>[
    ('the in-memory store', () async => MemoryDayRepository()),
    (
      'the Drift store',
      () async {
        final database = AppDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        return DriftDayRepository(database);
      },
    ),
  ]) {
    group('readDay, in $name', () {
      test('reads the day of one owner, each box as rule R2 has it: a late '
          'undo that lost to a longer chain leaves the box checked', () async {
        final days = await open();
        expect((await days.readDay(_owner, _sunday)).items, isEmpty);
        await days.storeArrived(_owner, <CompletionEvent>[
          _sent('amen', 1, done: true),
          _sent('undo', 2, done: false, replaces: 'amen'),
          _sent('again', 3, done: true, replaces: 'undo'),
        ]);
        await days.storeArrived(_owner, <CompletionEvent>[
          _sent('late-undo', 2, done: false, replaces: 'amen'),
        ]);

        // The event stored last asks for the box to be clear.
        final events = await days.eventsFor(
          _owner,
          _sunday,
          DayItems.devotional,
        );
        expect(events.last.id, eid('late-undo'));
        expect(events.last.done, isFalse);

        final record = await days.readDay(_owner, _sunday);
        expect(record.ownerId, _owner);
        expect(record.day, _sunday);
        expect(record.isDone(DayItems.devotional), isTrue);
        expect(record.items[DayItems.devotional]!.latestEventId, eid('again'));
        expect(record, await days.watchDay(_owner, _sunday).first);
        // Another owner's day, and another day, are their own.
        expect((await days.readDay('local-other', _sunday)).items, isEmpty);
        expect((await days.readDay(_owner, _sunday.previous)).items, isEmpty);
      });

      test('sees a tap of this phone the moment it is stored', () async {
        final days = await open();
        await days.record(
          CompletionEvent.complete(
            id: eid('tap'),
            ownerId: _owner,
            item: DayItems.devotional,
            tappedAt: DateTime(2026, 11, 15, 9),
          ),
        );
        final checked = await days.readDay(_owner, _sunday);
        expect(checked.isDone(DayItems.devotional), isTrue);

        await days.record(
          CompletionEvent.undo(
            id: eid('tap-undo'),
            ownerId: _owner,
            item: DayItems.devotional,
            day: _sunday,
            completion: checked.items[DayItems.devotional]!,
            tappedAt: DateTime(2026, 11, 15, 9, 1),
          ),
        );
        final cleared = await days.readDay(_owner, _sunday);
        expect(cleared.isDone(DayItems.devotional), isFalse);
      });
    });
  }
}
