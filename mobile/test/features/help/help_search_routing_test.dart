import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/help_search_launcher.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/help/presentation/help_search_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

import '../../support/fs_test_support.dart';

const String _draft = 'half-written prayer for my brother';

/// Opens the search from the page on screen, asks, and taps the answer. The
/// notice is left on screen: it is looked at before it times out.
Future<void> _askAndGo(
  WidgetTester tester,
  String query,
  String topicId,
) async {
  await tester.tap(heroButton(FsHeroActionKind.search));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(HelpSearchPage.queryKey), query);
  await tester.pumpAndSettle();
  final go = find.byKey(HelpSearchPage.goKey(topicId));
  // On a small screen with large text the button starts below the fold.
  await tester.ensureVisible(go);
  await tester.pumpAndSettle();
  await tester.tap(go);
  // Let the search exit, the branch change and the notice animate in.
  await tester.pumpAndSettle();
}

/// Checks that the notice expires without a second one taking its place.
Future<void> _waitOutNotice(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  expect(find.byType(SnackBar), findsNothing);
}

/// Leaves a new journal entry open on Today's tab with words in it, then
/// moves to Train.
Future<void> _leaveDraftOnToday(WidgetTester tester) async {
  await _askAndGo(tester, 'new entry', 'new-entry');
  expect(find.byType(JournalEntryPage), findsOneWidget);
  await typeInto(tester, entryBox, _draft);
  await openTab(tester, 'Train');
  expect(find.byType(TrainPage), findsOneWidget);
}

void _expectDraftKept(WidgetTester tester) {
  expect(find.byType(JournalEntryPage), findsOneWidget);
  expect(tester.widget<TextField>(entryBox).controller!.text, _draft);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('asking for the tab he is on says so and loses nothing', (
    tester,
  ) async {
    await pumpApp(tester);

    await _askAndGo(tester, 'today', 'today');

    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.text(helpAlreadyHereNotice('Today')), findsOneWidget);

    // Asked again with the notice still up: no second notice is layered.
    await _askAndGo(tester, 'today', 'today');
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    await _waitOutNotice(tester);
  });

  testWidgets('from Train, a page asked for under Today never replaces an '
      'entry left open there', (tester) async {
    await pumpApp(tester);
    await _leaveDraftOnToday(tester);

    await _askAndGo(tester, 'devotional', 'devotional');

    expect(find.byType(DevotionalPage), findsNothing);
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    _expectDraftKept(tester);

    await _waitOutNotice(tester);
    await openTab(tester, 'Train');
    await openTab(tester, 'Today');
    _expectDraftKept(tester);
  });

  testWidgets('from Train, Settings never replaces an entry left open on '
      'Today', (tester) async {
    await pumpApp(tester);
    await _leaveDraftOnToday(tester);

    await _askAndGo(tester, 'Settings', 'settings');

    expect(find.byType(SettingsPage), findsNothing);
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    _expectDraftKept(tester);
  });

  testWidgets('from Today, a workout left open on Train is kept with its back '
      'stack', (tester) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tester.ensureVisible(trainTodayRow);
    await tester.pumpAndSettle();
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsOneWidget);
    await openTab(tester, 'Today');
    expect(find.byType(TodayPage), findsOneWidget);

    await _askAndGo(tester, 'rest timer', 'rest-timer');

    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.text(helpKeptPageNotice('Train')), findsOneWidget);

    await tester.pumpAndSettle();
    await systemBack(tester);
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(WorkoutPage), findsNothing);
  });

  testWidgets('a tab at its first page still opens the answer, from Train', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Train');

    await _askAndGo(tester, 'devotional', 'devotional');

    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(find.text(helpKeptPageNotice('Today')), findsNothing);
    await tester.pumpAndSettle();
    await systemBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('a small screen with large text keeps the draft and the notice '
      'readable', (tester) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 2);
    await _leaveDraftOnToday(tester);

    await _askAndGo(tester, 'devotional', 'devotional');

    expect(find.byType(DevotionalPage), findsNothing);
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    _expectDraftKept(tester);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The notice covers the foot of a small screen until it leaves. Wait for
    // that, then use the tabs as he would.
    await _waitOutNotice(tester);
    await openTab(tester, 'Train');
    expect(find.byType(TrainPage), findsOneWidget);
    await openTab(tester, 'Today');
    _expectDraftKept(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a repeated request never layers or queues a second notice', (
    tester,
  ) async {
    await pumpApp(tester);
    await _leaveDraftOnToday(tester);

    await _askAndGo(tester, 'devotional', 'devotional');
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);

    // Back to Train at once, with the first notice still up, and ask again.
    await openTab(tester, 'Train');
    await _askAndGo(tester, 'Settings', 'settings');

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    _expectDraftKept(tester);
    await _waitOutNotice(tester);
  });

  testWidgets('alternating notices stay deduplicated in the snackbar queue', (
    tester,
  ) async {
    await pumpApp(tester);
    final today = helpAlreadyHereNotice('Today');
    final train = helpAlreadyHereNotice('Train');
    final messenger = ScaffoldMessenger.of(
      tester.element(find.byType(TodayPage)),
    );
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Unrelated notice'),
        duration: Duration(minutes: 1),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, 100),
      ),
    );
    await tester.pumpAndSettle();
    await _askAndGo(tester, 'today', 'today');
    await openTab(tester, 'Train');
    expect(find.byType(TrainPage), findsOneWidget);
    await _askAndGo(tester, 'train', 'train');
    await openTab(tester, 'Today');
    await _askAndGo(tester, 'today', 'today');
    expect(find.text('Unrelated notice'), findsOneWidget);

    for (final message in [today, train]) {
      messenger.hideCurrentSnackBar();
      await tester.pumpAndSettle();
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).content,
        isA<Text>().having((text) => text.data, 'message', message),
      );
    }
    messenger.hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    await _askAndGo(tester, 'today', 'today');
    expect(find.text(today), findsOneWidget);
  });
}
