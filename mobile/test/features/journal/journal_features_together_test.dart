import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/domain/self_check.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/fs_test_support.dart';

// "On this day", the saved card and the Sabbath self-check, each built ahead
// of its own decision, on one journal.

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void main() {
  setUpAll(loadAppFonts);

  testWidgets('on a Sabbath one year after a self-check: "Be watchful" stands '
      'above "On this day", which shows none of that day\'s words; the new '
      'self-check says it is saved on its own card; a new entry after it has '
      'the saved card', (tester) async {
    const oldWords = 'Where was I weak this week?\nI lied to my wife.';
    final store = testStore();
    await tester.runAsync(() async {
      await store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
      );
      await store.journal.apply(
        JournalChange.save(
          id: 'old-save',
          ownerId: store.ownerId,
          entryId: 'old',
          text: oldWords,
          source: JournalSource.watch,
          at: DateTime(2025, 11, 15, 20),
          prompt: SelfCheck.prompt,
        ),
      );
    });
    final app = await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 15, 20)),
    );
    await openTab(tester, 'Walk');

    final watchful = _key('fs-self-check-card');
    final onThisDay = _key('fs-journal-on-this-day');
    expect(
      tester.getBottomLeft(watchful).dy,
      lessThan(tester.getTopLeft(onThisDay).dy),
    );
    expect(find.textContaining('one year ago'), findsOneWidget);
    expect(
      find.descendant(
        of: onThisDay,
        matching: find.textContaining('I lied to my wife.'),
      ),
      findsNothing,
    );
    // Last year's is not today's.
    expect(_key('fs-self-check-start'), findsOneWidget);

    await tapVisible(tester, _key('fs-self-check-start'));
    await typeInto(
      tester,
      find.descendant(
        of: _key('fs-self-check-box-0'),
        matching: find.byType(TextField),
      ),
      'My temper.',
    );
    await tapVisible(tester, _key('fs-self-check-save'));
    expect(find.byType(JournalPage), findsOneWidget);
    expect(_key('fs-entry-saved'), findsNothing);
    expect(_key('fs-self-check-start'), findsNothing);
    expect(find.text('Done today. Saved to your journal.'), findsOneWidget);
    expect(onThisDay, findsOneWidget);

    await tapVisible(tester, _key('fs-journal-new'));
    await typeInto(tester, entryBox, 'Thankful.');
    await tapVisible(tester, entrySave);
    expect(_key('fs-entry-saved'), findsOneWidget);
    await tapVisible(tester, _key('fs-entry-saved-done'));
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(JournalPage), findsOneWidget);
    expect(await app.savedJournal(tester), hasLength(3));
  });
}
