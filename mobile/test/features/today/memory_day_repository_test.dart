import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';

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
        days.record(event('e1', true)),
        days.record(event('e2', false)),
      ]);
      await pumpEventQueue();
      expect(states, <bool>[false, true, false]);
    });

    test('says that it does not keep anything', () {
      expect(MemoryDayRepository().durable, isFalse);
    });
  });
}
