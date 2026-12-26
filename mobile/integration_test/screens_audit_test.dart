import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/tab_pages.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/creed_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'creed_restart_support.dart';
import 'device_walk_support.dart';
import 'journal_restart_support.dart';
import 'restart_support.dart'
    show amenButton, devotionalBox, goBack, readToTheEnd;
import 'workout_restart_support.dart';

/// Every built screen, at the phone's own text size, in one process:
/// does it open, is anything cut off, and does every control have a name
/// for a screen reader?
///
///     flutter test integration_test/screens_audit_test.dart -d <device>
///
/// Start with the app not installed; it ends by uninstalling the app. The
/// app starts on the next lifting day, so that a workout can be started.
/// See `device_walk_support.dart`, where `auditNow` says what is looked
/// for.
///
/// **The text size is the phone's.** The test changes nothing: set the
/// size on the phone first and run the test once for each size. On an
/// iPhone simulator, the largest size of Settings, Accessibility, Larger
/// Text, and back to the default:
///
///     xcrun simctl ui <device> content_size accessibility-extra-extra-extra-large
///     xcrun simctl ui <device> content_size large
///
/// It prints one line `DEVICE AUDIT: ...` with the screen, the text size
/// and the number of findings, one line `DEVICE AUDIT FINDING: ...` for
/// each, and fails if there is any. It also prints `DEVICE SHOT: <name>`
/// where a picture of the screen is worth taking.
///
/// What it does not do: it does not turn VoiceOver or TalkBack on, and no
/// one listens. It reads the tree they read.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every built screen opens, nothing is cut off, and every '
      'control has a name', (tester) async {
    // The tree a screen reader reads is built only while something asks
    // for it.
    final handle = tester.ensureSemantics();
    try {
      await _walk(tester);
    } finally {
      handle.dispose();
    }
  });
}

/// Opens every built screen in turn and audits each. Ends by printing
/// what was found and failing if anything was.
Future<void> _walk(WidgetTester tester) async {
  await startAppOn(tester, LaterDayClock(daysLater: 0));

  Finder pageScroller(Type page) => scrollableOf(page).first;

  // At a large text size a page is long and builds its lower parts only
  // when they are scrolled to. So the walk scrolls a page down from its
  // top until what it wants is built and on screen, and taps it then.
  Future<void> reach(Finder target, Type page) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: pageScroller(page),
      maxScrolls: 400,
    );
    await tester.pumpAndSettle();
  }

  Future<void> reachAndTap(Finder target, Type page) async {
    await reach(target, page);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openTab(String label) async {
    await tester.tap(tabNamed(label));
    await tester.pumpAndSettle();
  }

  // Today.
  await auditPage(tester, 'today', scrollable: pageScroller(TodayPage));

  // Settings, and the build status page under it.
  await showAndTap(tester, heroButton('profile'));
  expect(find.byType(SettingsPage), findsOneWidget);
  await auditPage(tester, 'settings', scrollable: pageScroller(SettingsPage));
  await reachAndTap(buttonLabelled('Build status'), SettingsPage);
  expect(find.byType(FoundationHomeScreen), findsOneWidget);
  await auditPage(
    tester,
    'build-status',
    scrollable: pageScroller(FoundationHomeScreen),
  );
  await tester.tap(find.byTooltip('Back'));
  await tester.pumpAndSettle();
  await backFrom(tester, SettingsPage);
  expect(find.byType(TodayPage), findsOneWidget);

  // His creed: the box to write it, then the sentence. The box is left
  // unchecked, so the counts below are the devotional's and the workout's.
  await reachAndTap(missionBox, TodayPage);
  expect(find.byType(CreedPage), findsOneWidget);
  await auditPage(tester, 'creed-writing', scrollable: pageScroller(CreedPage));
  await tester.enterText(fieldIn('fs-creed-box'), restartCreed);
  await tester.pumpAndSettle();
  await showForTap(tester, creedPart('save'));
  await tester.tap(creedPart('save'));
  await waitFor(
    tester,
    () => creedPart('words').evaluate().isNotEmpty,
    what: 'the creed to be saved',
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await auditPage(tester, 'creed', scrollable: pageScroller(CreedPage));
  await backFrom(tester, CreedPage);

  // The reading: locked, in the BSB and in the ESV.
  await reachAndTap(devotionalBox, TodayPage);
  expect(find.byType(DevotionalPage), findsOneWidget);
  await auditPage(tester, 'reading', scrollable: pageScroller(DevotionalPage));
  final esv = find.byWidgetPredicate(
    (Widget widget) => widget is FsButton && widget.label == 'ESV',
  );
  await showAndTap(tester, esv);
  await auditPage(
    tester,
    'reading-esv',
    scrollable: pageScroller(DevotionalPage),
    shots: false,
  );

  // "Write it down": typed, then saved.
  final box = fieldIn('fs-journal-box');
  await tester.ensureVisible(box);
  await tester.pumpAndSettle();
  await tester.enterText(
    box,
    'Audit entry. These words are here so that the journal has a row.',
  );
  await tester.pumpAndSettle();
  auditNow(tester, 'reading-writing');
  await deviceShot(tester, 'reading-writing');
  await showForTap(tester, journalSaveButton);
  await tester.tap(journalSaveButton);
  await waitFor(
    tester,
    () => journalMessage.evaluate().isNotEmpty,
    what: 'the journal to answer the save',
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  auditNow(tester, 'reading-saved');
  await deviceShot(tester, 'reading-saved');

  // Amen, at the end of the reading; then the reading once it is done.
  await readToTheEnd(tester);
  auditNow(tester, 'reading-end');
  await deviceShot(tester, 'reading-end');
  await tester.tap(amenButton);
  await waitFor(
    tester,
    () => find.byType(TodayPage).evaluate().isNotEmpty,
    what: 'Today, after Amen was saved',
  );
  await auditPage(
    tester,
    'today-after-amen',
    scrollable: pageScroller(TodayPage),
  );
  await reachAndTap(devotionalBox, TodayPage);
  await auditPage(
    tester,
    'reading-done',
    scrollable: pageScroller(DevotionalPage),
    shots: false,
  );
  await goBack(tester);

  // The journal on Walk: the list, an entry, the second tap of Delete,
  // and a new entry.
  await openTab('Walk');
  await waitForJournal(tester);
  await auditPage(tester, 'journal', scrollable: pageScroller(JournalPage));
  await reachAndTap(journalRows.first, JournalPage);
  expect(find.byType(JournalEntryPage), findsOneWidget);
  await auditPage(
    tester,
    'journal-entry',
    scrollable: pageScroller(JournalEntryPage),
  );
  await reachAndTap(entryDelete, JournalEntryPage);
  auditNow(tester, 'journal-entry-delete-asked');
  await reachAndTap(
    find.byKey(const ValueKey<String>('fs-entry-close')),
    JournalEntryPage,
  );
  await waitForJournal(tester);
  await reachAndTap(
    find.byKey(const ValueKey<String>('fs-journal-new')),
    JournalPage,
  );
  expect(find.byType(JournalEntryPage), findsOneWidget);
  await auditPage(
    tester,
    'journal-new',
    scrollable: pageScroller(JournalEntryPage),
  );
  await reachAndTap(
    find.byKey(const ValueKey<String>('fs-entry-close')),
    JournalEntryPage,
  );
  await waitForJournal(tester);

  // Train, and today's workout before it is started.
  await openTab('Train');
  await waitFor(
    tester,
    () => find.byType(TrainPage).evaluate().isNotEmpty,
    what: 'Train',
  );
  await reach(trainTodayRow, TrainPage);
  await auditPage(tester, 'train', scrollable: pageScroller(TrainPage));
  await reachAndTap(trainTodayRow, TrainPage);
  await waitFor(
    tester,
    () => find.byType(WorkoutPage).evaluate().isNotEmpty,
    what: 'the workout page',
  );
  await reach(startWorkoutButton, WorkoutPage);
  await auditPage(
    tester,
    'workout-before',
    scrollable: pageScroller(WorkoutPage),
  );

  // The workout prayer.
  await showOnWorkoutPage(tester, startWorkoutButton);
  await tester.tap(startWorkoutButton);
  await tester.pumpAndSettle();
  expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
  await auditPage(
    tester,
    'workout-prayer',
    scrollable: find.descendant(
      of: find.byType(FsDialog),
      matching: find.byType(Scrollable),
    ),
  );
  await showAndTap(tester, prayerAmenButton);
  await pumpUntilFound(tester, workoutClock);

  // In progress, with one set logged and one half entered.
  await typeNumber(tester, repsField(0, 0), '5');
  await typeNumber(tester, weightField(0, 0), '135');
  await typeNumber(tester, weightField(0, 1), '140');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await auditPage(
    tester,
    'workout-live',
    scrollable: pageScroller(WorkoutPage),
  );

  // The check before finishing, and the locked summary.
  await showOnWorkoutPage(tester, finishWorkoutButton);
  await tester.tap(finishWorkoutButton);
  await tester.pumpAndSettle();
  final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
  await pumpUntilFound(tester, anyway);
  await auditPage(
    tester,
    'workout-finish-check',
    scrollable: find.descendant(
      of: find.byType(FsDialog),
      matching: find.byType(Scrollable),
    ),
  );
  await showAndTap(tester, anyway);
  await dragToTop(tester, scrollableOf(WorkoutPage));
  await reach(lockedSummary, WorkoutPage);
  await auditPage(
    tester,
    'workout-summary',
    scrollable: pageScroller(WorkoutPage),
  );

  // Train once the day is done, and Today with both boxes checked.
  await openTab('Train');
  await openTab('Train');
  await reach(trainTodayRow, TrainPage);
  await auditPage(
    tester,
    'train-done',
    scrollable: pageScroller(TrainPage),
    shots: false,
  );
  await openTab('Today');
  await openTab('Today');
  expect(find.byType(TodayPage), findsOneWidget);
  await auditPage(
    tester,
    'today-done',
    scrollable: pageScroller(TodayPage),
    shots: false,
  );

  // The three tabs that are not built yet.
  for (final label in <String>['Fuel', 'Board', 'Rally']) {
    await openTab(label);
    expect(find.byType(TabPlaceholderPage), findsOneWidget);
    await auditPage(
      tester,
      'tab-${label.toLowerCase()}',
      scrollable: pageScroller(TabPlaceholderPage),
    );
  }

  expectAuditClean(tester);
}
