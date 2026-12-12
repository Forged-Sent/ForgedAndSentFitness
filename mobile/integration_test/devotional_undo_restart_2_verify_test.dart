import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart';

/// Second half of the devotional undo restart test. Run it after
/// `devotional_undo_restart_1_undo_test` has said Amen and undone it, and
/// the app's process has been stopped, on the same local day.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again, the undone box '
      'is still clear, and Amen checks it once more', (tester) async {
    await startApp(tester);
    final today = LocalDate.of(DateTime.now());

    // The new process opened the file the first half wrote. It holds the
    // Amen and the Undo that replaced it, so the clear box below is the
    // undo that was kept, not a file with nothing in it.
    final first = await storedDevotionalEvents(tester, today);
    expect(
      first.map((e) => e.done),
      <bool>[true, false],
      reason:
          'The file does not hold one Amen and one Undo for today. Run '
          'devotional_undo_restart_1_undo_test first, with --no-uninstall, '
          'on the same local day.',
    );
    expect(first[1].replacesEventId, first[0].id);
    expect(await itemStored(tester, today, DayItems.devotional), isFalse);
    await showDevotionalBox(tester);
    expect(devotionalChecked(tester), isFalse);
    expect(
      tester.widget<FsBoxRow>(devotionalBox).subtitle,
      isNot('Read today'),
    );
    expect((await todaysHeader(tester)).note, streakLine(0));

    // The reading is locked again, as for a day not yet read, and an Amen
    // after the undo checks the box.
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(tester.widget<FsButton>(amenButton).onPressed, isNull);
    await readToTheEnd(tester);
    expect(tester.widget<FsButton>(amenButton).label, 'Amen');
    await tester.tap(amenButton);
    await pumpUntil(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen was saved',
    );
    await showDevotionalBox(tester);
    await pumpUntil(
      tester,
      () => devotionalChecked(tester),
      what: 'the devotional box to be checked',
    );
    expect(await itemStored(tester, today, DayItems.devotional), isTrue);
    expect((await todaysHeader(tester)).note, streakLine(1));
    // The new Amen is a third event, after the two the first half left.
    final after = await storedDevotionalEvents(tester, today);
    expect(after.map((e) => e.done), <bool>[true, false, true]);
    expect(after.take(2).map((e) => e.id), first.map((e) => e.id));
  });
}

/// Every event the real database file holds for the devotional box on
/// [day], oldest first.
Future<List<CompletionEvent>> storedDevotionalEvents(
  WidgetTester tester,
  LocalDate day,
) {
  final store = storeOf(tester);
  return store.days.eventsFor(store.ownerId, day, DayItems.devotional);
}
