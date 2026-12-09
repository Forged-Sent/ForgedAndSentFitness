import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'midnight_support.dart';
import 'restart_support.dart'
    show
        amenButton,
        devotionalBox,
        devotionalChecked,
        goBack,
        pumpUntil,
        readToTheEnd,
        scrollableOf,
        showDevotionalBox;

/// Midnight passes while a reading is open, on a device. See
/// `midnight_support.dart` for the clock and how this is run.
///
/// He opens the day's reading a little before midnight and reads to its
/// end, so Amen is unlocked, and does not tap it. At midnight the page
/// changes by itself to the new day's reading, from the top, with Amen
/// locked again and one line that says why. He is not credited for a
/// reading he has not opened: nothing is saved for either day. Today
/// shows the new date and an unchecked box, and the new day's Amen is
/// saved for the new day.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('midnight with the reading open: the new day’s reading from '
      'the top, Amen locked again, and nothing saved for either day', (
    tester,
  ) async {
    final clock = BeforeMidnightClock(secondsBefore: 50);
    final day = clock.firstDay;
    final next = day.addDays(1);
    await startAppOn(tester, clock);
    expect(heroOf(tester).kicker, heroDateLine(day));

    // The old day's reading, read to its end: Amen is unlocked.
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    FsReadingHeader readingHeader() =>
        tester.widget<FsReadingHeader>(find.byType(FsReadingHeader));
    expect(readingHeader().title, monthAndDay(day));
    await readToTheEnd(tester);
    expect(tester.widget<FsButton>(amenButton).onPressed, isNotNull);
    final reading = scrollableOf(DevotionalPage);
    expect(offsetOf(tester, reading), greaterThan(100));
    expect(
      LocalDate.of(clock.now()),
      day,
      reason:
          'Midnight came before the reading was read to its end. The '
          'device was too slow for this run: run the test again.',
    );
    final notice = find.byKey(const ValueKey<String>('fs-new-day'));
    expect(notice, findsNothing);

    // Midnight. He touches nothing.
    await waitForMidnight(tester, clock, day);
    await waitFor(
      tester,
      () => notice.evaluate().isNotEmpty,
      what: 'the page to change to the new day’s reading',
    );

    // The new day's reading, from the top, Amen locked, and why.
    expect(tester.widget<Text>(notice).data, newDayNotice);
    expect(readingHeader().title, monthAndDay(next));
    expect(offsetOf(tester, reading), 0);
    final amen = tester.widget<FsButton>(amenButton);
    expect(amen.onPressed, isNull);
    expect(amen.label, 'Scroll to the bottom to say Amen');

    // Nothing was saved, for the old day or the new one.
    expect(await itemStored(tester, day, DayItems.devotional), isFalse);
    expect(await itemStored(tester, next, DayItems.devotional), isFalse);

    // Today shows the new date, and its box is not checked.
    await goBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);
    expect((await todaysHeader(tester)).kicker, heroDateLine(next));
    await showDevotionalBox(tester);
    expect(devotionalChecked(tester), isFalse);

    // The new day's reading, read and said Amen to, is saved for the new
    // day and for no other.
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await readToTheEnd(tester);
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
    expect(await itemStored(tester, next, DayItems.devotional), isTrue);
    expect(await itemStored(tester, day, DayItems.devotional), isFalse);
    expect((await todaysHeader(tester)).note, streakLine(1));
  });
}
