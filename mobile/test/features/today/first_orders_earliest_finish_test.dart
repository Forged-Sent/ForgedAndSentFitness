import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

class _FullDisk extends MemorySettingsRepository {
  @override
  Future<void> markFirstOrdersGone() async => throw StateError('Save refused');
}

void main() {
  setUpAll(loadAppFonts);
  // Only completion events are available on this device. Two workouts can
  // begin on Monday, even when one finishes after midnight on Tuesday.
  for (final pending in <bool>[false, true]) {
    testWidgets(
      pending
          ? 'a pending Monday finish cannot dismiss First orders on restart'
          : 'the earlier of two Monday workouts settles First orders on restart',
      (tester) async {
        final settings = _FullDisk();
        final app = await pumpApp(
          tester,
          store: testStore(settings: settings),
          clock: TestClock(DateTime(2026, 11, 9, 9)),
        );
        await completeDevotional(tester);
        CompletionEvent finish(String id, int date, {bool waiting = false}) =>
            CompletionEvent(
              id: eid(id),
              ownerId: app.ownerId,
              day: const LocalDate(2026, 11, 9),
              item: DayItems.workout,
              done: true,
              tappedAtUtc: DateTime.utc(2026, 11, date, 21),
              utcOffset: Duration.zero,
              chainLength: waiting ? 3 : 1,
              replacesEventId: waiting ? eid('missing') : null,
            );
        await tester.runAsync(() async {
          final early = finish('early', 9, waiting: pending);
          final late = finish('later', 10);
          // Exercise both insertion orders. The last event alone would
          // give the wrong answer in both cases.
          final events = pending ? [late, early] : [early, late];
          for (final event in events) {
            expect(await app.store.days.storeArrived(app.ownerId, [event]), 1);
          }
          expect(await settings.watchFirstOrdersGone().first, isFalse);
        });
        app.clock.time = DateTime(2026, 11, 16, 9);
        await relaunchApp(tester, app);
        expect(
          find.byKey(const ValueKey<String>('fs-first-orders')),
          pending ? findsOneWidget : findsNothing,
        );
      },
    );
  }
}
