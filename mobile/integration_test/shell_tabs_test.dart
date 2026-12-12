import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/tab_pages.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_colors.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_restart_support.dart' show openEntryWords;
import 'restart_support.dart';
import 'workout_restart_support.dart' show trainTodayRow;

/// The shell on a device (build step S0): the app opens on Today, the six
/// tabs each open their page, the three tabs that have pages under them
/// (Today, Train, Walk) keep them while he is on another, the two round
/// buttons in Today's header that do something open Settings and a new
/// journal entry, and light and dark follow the phone. One process;
/// nothing here needs a restart. The app starts on the next lifting day,
/// like the workout restart test, so that Train has a workout to open.
/// See `device_walk_support.dart` for how these tests are run.
///
///     flutter test integration_test/shell_tabs_test.dart -d <device>
///
/// **It needs a hand from outside the app, twice,** to change the phone's
/// appearance: when it prints `DEVICE DO: appearance dark` and
/// `DEVICE DO: appearance light`, run, within 40 seconds,
///
///     xcrun simctl ui <device> appearance dark     (then: light)
///
/// On Android: `adb -s <device> shell cmd uimode night yes` (then: `no`).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the shell: Today first, six tabs that each keep their own '
      'pages, Settings and the pen from Today, and light and dark from the '
      'phone', (tester) async {
    final handle = tester.ensureSemantics();
    // On a lifting day, so that Train has a workout page to open.
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);

    // App start: Today, under the brand bar, with the date of the app's
    // clock.
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.text('FORGED & SENT'), findsOneWidget);
    expect(heroOf(tester).title, 'Today’s Mission');
    expect(heroOf(tester).kicker, heroDateLine(LocalDate.of(clock.now())));

    // Six tabs, in v254's order, each a named button for a screen reader.
    const tabs = <String>['Today', 'Fuel', 'Train', 'Walk', 'Board', 'Rally'];
    final shell = tester.widget<FsShell>(find.byType(FsShell));
    expect(
      shell.destinations.map((FsShellDestination d) => d.label).toList(),
      tabs,
    );
    for (final label in tabs) {
      expect(
        tester.getSemantics(tabNamed(label)),
        isSemantics(
          label: label,
          isButton: true,
          isSelected: label == 'Today',
          hasTapAction: true,
        ),
        reason: 'the $label tab',
      );
    }

    // Each tab opens its page.
    await tester.tap(tabNamed('Fuel'));
    await tester.pumpAndSettle();
    expect(find.byType(TabPlaceholderPage), findsOneWidget);
    expect(heroOf(tester).title, 'Fuel');
    expect(find.text('Fuel arrives in a later step.'), findsOneWidget);

    await tester.tap(tabNamed('Train'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
    expect(heroOf(tester).title, 'Train');

    await tester.tap(tabNamed('Walk'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalPage), findsOneWidget);
    expect(heroOf(tester).title, 'My journal');

    await tester.tap(tabNamed('Board'));
    await tester.pumpAndSettle();
    expect(heroOf(tester).title, 'Standings');
    expect(find.text('Board arrives in a later step.'), findsOneWidget);

    await tester.tap(tabNamed('Rally'));
    await tester.pumpAndSettle();
    expect(heroOf(tester).title, 'Rally');
    expect(find.text('Rally arrives in a later step.'), findsOneWidget);
    expect(
      tester.getSemantics(tabNamed('Rally')),
      isSemantics(label: 'Rally', isButton: true, isSelected: true),
    );

    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);

    // Each tab keeps its own pages. He opens the reading on Today and
    // scrolls into it, looks at Train, and comes back to the reading
    // where he left it.
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    await tester.drag(
      scrollableOf(DevotionalPage).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    double readingOffset() => tester
        .state<ScrollableState>(scrollableOf(DevotionalPage).first)
        .position
        .pixels;
    final left = readingOffset();
    expect(left, greaterThan(100));

    await tester.tap(tabNamed('Train'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(DevotionalPage), findsNothing);
    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(readingOffset(), left);

    // Train keeps its own pages too. He opens today's workout, looks at
    // Today, and finds the workout page still open on Train; a tap on the
    // tab he is on returns it to its first page.
    await tester.tap(tabNamed('Train'));
    await tester.pumpAndSettle();
    await waitFor(
      tester,
      () => trainTodayRow.evaluate().isNotEmpty,
      what: 'today’s session on Train',
    );
    await showAndTap(tester, trainTodayRow);
    await waitFor(
      tester,
      () => find.byType(WorkoutPage).evaluate().isNotEmpty,
      what: 'the workout page',
    );
    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsNothing);
    expect(find.byType(DevotionalPage), findsOneWidget);
    await tester.tap(tabNamed('Train'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.byType(TrainPage), findsNothing);
    await tester.tap(tabNamed('Train'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsNothing);
    expect(find.byType(TrainPage), findsOneWidget);

    // On Walk he starts an entry, looks at Today, and finds the entry
    // page still open on Walk.
    await tester.tap(tabNamed('Walk'));
    await tester.pumpAndSettle();
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    expect(find.byType(JournalEntryPage), findsOneWidget);
    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(find.byType(JournalEntryPage), findsNothing);
    await tester.tap(tabNamed('Walk'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsOneWidget);

    // A tap on the tab he is on returns it to its first page.
    await tester.tap(tabNamed('Walk'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(JournalPage), findsOneWidget);
    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);

    // The round profile button on Today opens Settings; Back returns.
    await topOfToday(tester);
    expect(
      tester.getSemantics(heroButton('profile')),
      isSemantics(label: 'Settings', isButton: true, hasTapAction: true),
    );
    await tester.tap(heroButton('profile'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(heroOf(tester).title, 'Settings');
    await goBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);

    // The pen on Today opens a new journal entry; Close leaves it for the
    // journal under Today, and Back there returns to Today.
    expect(
      tester.getSemantics(heroButton('journal')),
      isSemantics(
        label: 'New journal entry',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(heroButton('journal'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsOneWidget);
    // A new entry: the page is for no entry that exists, and its box is
    // empty.
    expect(
      tester.widget<JournalEntryPage>(find.byType(JournalEntryPage)).entryId,
      isNull,
    );
    expect(openEntryWords(tester), '');
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-close')),
    );
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(JournalPage), findsOneWidget);
    await goBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);

    // Light and dark follow the phone. The phone is switched from outside
    // the app; the app is told nothing else.
    Brightness phone() => tester.platformDispatcher.platformBrightness;
    BuildContext page() => tester.element(find.byType(TodayPage));
    Future<void> expectFollows(Brightness wanted) async {
      deviceDo('appearance ${wanted.name}');
      await waitFor(
        tester,
        () => phone() == wanted,
        what:
            'the phone to be switched to ${wanted.name} appearance from '
            'outside the app (see the top of this file)',
        seconds: 40,
      );
      expect(Theme.of(page()).brightness, wanted);
      expect(
        FsColors.of(page()).background,
        wanted == Brightness.dark
            ? FsColors.dark.background
            : FsColors.light.background,
      );
      await deviceShot(tester, 'shell-today-${wanted.name}');
    }

    final first = phone();
    final other = first == Brightness.dark ? Brightness.light : Brightness.dark;
    expect(Theme.of(page()).brightness, first);
    await expectFollows(other);
    await expectFollows(first);

    handle.dispose();
  });
}
