import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/help_search_launcher.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/help/presentation/help_search_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/fs_test_support.dart';

const String _draft = 'half-written prayer for my brother';

class _HeldPlan extends TestWorkoutRepository {
  _HeldPlan(super.days, this.gate);
  final Completer<void> gate;

  @override
  Future<WorkoutPlan> ensurePlan(
    String ownerId,
    WorkoutPlan Function() create,
  ) async {
    await gate.future;
    return super.ensurePlan(ownerId, create);
  }
}

LocalStore _heldStore(Completer<void> gate) {
  final base = testStore();
  return LocalStore(
    ownerId: base.ownerId,
    days: base.days,
    journal: base.journal,
    settings: base.settings,
    workouts: _HeldPlan(base.days, gate),
    close: base.close,
  );
}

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

Finder _settingsHeading(String title) =>
    find.descendant(of: find.byType(SettingsPage), matching: find.text(title));

ScrollPosition _settingsPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

Future<void> _scrollSettingsToTop(WidgetTester tester) async {
  _settingsPosition(tester).jumpTo(0);
  await tester.pumpAndSettle();
}

/// What the two settings Help points at currently show.
List<Object?> _shownSettings(WidgetTester tester) => <Object?>[
  for (final name in <String>['dark', 'light', 'phone'])
    tester
        .widget<FsButton>(find.byKey(ValueKey<String>('fs-appearance-$name')))
        .selected,
  tester
      .widget<Switch>(find.byKey(const ValueKey<String>('fs-preview-points')))
      .value,
];

void main() {
  setUpAll(loadAppFonts);

  for (final (query, id, heading) in <(String, String, String)>[
    ('dark mode', 'appearance', 'Appearance'),
    ('preview points', 'points', 'Points'),
  ]) {
    testWidgets('$heading is revealed on a small phone, again from Settings '
        'and after leaving', (tester) async {
      await pumpApp(tester, size: const Size(320, 568), textScale: 3.12);
      await _askAndGo(tester, query, id);
      expect(_settingsHeading(heading).hitTestable(), findsOneWidget);
      expect(_settingsPosition(tester).pixels, greaterThan(0));
      final shown = _shownSettings(tester);

      await _scrollSettingsToTop(tester);
      await _askAndGo(tester, query, id);
      expect(_settingsHeading(heading).hitTestable(), findsOneWidget);
      expect(_settingsPosition(tester).pixels, greaterThan(0));
      expect(find.byType(SnackBar), findsNothing);

      await systemBack(tester);
      expect(find.byType(TodayPage), findsOneWidget);
      await _askAndGo(tester, query, id);
      expect(_settingsHeading(heading).hitTestable(), findsOneWidget);
      expect(_shownSettings(tester), shown);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a generic Settings answer recognizes the open Settings page', (
    tester,
  ) async {
    await pumpApp(tester);
    await openSettings(tester);
    final state = tester.element(find.byType(SettingsPage));
    await _askAndGo(tester, 'Settings', 'settings');
    expect(tester.element(find.byType(SettingsPage)), same(state));
    expect(find.text(helpAlreadyHereNotice('Settings')), findsOneWidget);
    expect(find.text(helpKeptPageNotice('Today')), findsNothing);
  });

  testWidgets(
    'from Train returns to the open devotional without a kept notice',
    (tester) async {
      await pumpApp(tester);
      await openDevotional(tester);
      final state = tester.element(find.byType(DevotionalPage));
      await openTab(tester, 'Train');
      await _askAndGo(tester, 'devotional', 'devotional');
      expect(tester.element(find.byType(DevotionalPage)), same(state));
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('from Train returns to the requested journal draft as it was', (
    tester,
  ) async {
    await pumpApp(tester);
    await _leaveDraftOnToday(tester);
    await _askAndGo(tester, 'new entry', 'new-entry');
    _expectDraftKept(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Settings left open under Today is revealed from Train', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 2);
    await _askAndGo(tester, 'dark mode', 'appearance');
    final shown = _shownSettings(tester);
    await openTab(tester, 'Train');

    await _askAndGo(tester, 'preview points', 'points');

    expect(_settingsHeading('Points').hitTestable(), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(_shownSettings(tester), shown);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page open over Settings is kept instead of revealing', (
    tester,
  ) async {
    await pumpApp(tester);
    await _askAndGo(tester, 'Settings', 'settings');
    await tapVisible(
      tester,
      find.byWidgetPredicate(
        (widget) => widget is FsButton && widget.label == 'Build status',
      ),
    );
    expect(find.byType(SettingsPage), findsNothing);
    await openTab(tester, 'Train');

    await _askAndGo(tester, 'dark mode', 'appearance');

    expect(find.byType(SettingsPage), findsNothing);
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    await _waitOutNotice(tester);
    await systemBack(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_settingsPosition(tester).maxScrollExtent, greaterThanOrEqualTo(0));
  });

  testWidgets('Appearance never replaces an entry left open on Today', (
    tester,
  ) async {
    await pumpApp(tester);
    await _leaveDraftOnToday(tester);

    await _askAndGo(tester, 'light mode', 'appearance');

    expect(find.byType(SettingsPage), findsNothing);
    expect(find.text(helpKeptPageNotice('Today')), findsOneWidget);
    _expectDraftKept(tester);
  });

  testWidgets('Move a day opens Your week on a small phone', (tester) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 3.12);
    await _askAndGo(tester, 'move training day', 'move-day');
    expect(find.byType(TrainPage), findsOneWidget);
    expect(
      find.text('Your week is not available yet. Try again.'),
      findsNothing,
    );
    expect(find.text('Your week'), findsOneWidget);
    expect(find.text('Your week').hitTestable(), findsOneWidget);
    expect(find.text(helpAlreadyHereNotice('Train')), findsNothing);
    expect(find.byType(WorkoutPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Move a day reveals the week when already on Train', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 2);
    await openTab(tester, 'Train');
    await _askAndGo(tester, 'move training day', 'move-day');
    expect(find.text('Your week').hitTestable(), findsOneWidget);
    expect(find.text(helpAlreadyHereNotice('Train')), findsNothing);
  });

  testWidgets('Move a day keeps an open workout instead of replacing it', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tester.ensureVisible(trainTodayRow);
    await tester.pumpAndSettle();
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsOneWidget);
    await openTab(tester, 'Today');
    await _askAndGo(tester, 'move training day', 'move-day');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.text(helpKeptPageNotice('Train')), findsOneWidget);
    await systemBack(tester);
    expect(find.byType(TrainPage), findsOneWidget);
  });

  testWidgets('a delayed week cannot reveal after leaving Train', (
    tester,
  ) async {
    final gate = Completer<void>();
    final store = _heldStore(gate);
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });
    await pumpApp(
      tester,
      store: store,
      size: const Size(320, 568),
      textScale: 2,
    );
    await _askAndGo(tester, 'move training day', 'move-day');
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.text('Your week'), findsNothing);
    await openTab(tester, 'Today');
    gate.complete();
    await tester.pumpAndSettle();
    await openTab(tester, 'Train');
    final trainScroll = find
        .descendant(
          of: find.byType(TrainPage),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(tester.state<ScrollableState>(trainScroll).position.pixels, 0);
    expect(
      find.text('Your week is not available yet. Try again.'),
      findsNothing,
    );
  });

  testWidgets('a delayed week is revealed when it becomes available', (
    tester,
  ) async {
    final gate = Completer<void>();
    final store = _heldStore(gate);
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });
    await pumpApp(
      tester,
      store: store,
      size: const Size(320, 568),
      textScale: 2,
    );
    await _askAndGo(tester, 'move training day', 'move-day');
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Your week').hitTestable(), findsOneWidget);
  });

  for (final timeout in [false, true]) {
    testWidgets(
      'a root dialog prevents ${timeout ? 'timeout notice' : 'delayed reveal'}',
      (tester) async {
        final gate = Completer<void>();
        final store = _heldStore(gate);
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        await pumpApp(
          tester,
          store: store,
          size: const Size(320, 568),
          textScale: 2,
        );
        await _askAndGo(tester, 'move training day', 'move-day');
        expect(find.text('Your week'), findsNothing);
        final trainContext = tester.element(find.byType(TrainPage));
        unawaited(
          showDialog<void>(
            context: trainContext,
            useRootNavigator: true,
            builder: (context) =>
                const AlertDialog(title: Text('Covering dialog')),
          ),
        );
        await tester.pumpAndSettle();
        if (timeout) {
          await tester.pump(const Duration(seconds: 6));
        } else {
          gate.complete();
          await tester.pumpAndSettle();
        }
        expect(
          find.text('Your week is not available yet. Try again.'),
          findsNothing,
        );
        Navigator.of(
          tester.element(find.text('Covering dialog')),
          rootNavigator: true,
        ).pop();
        await tester.pumpAndSettle();
        if (!gate.isCompleted) gate.complete();
        await tester.pumpAndSettle();
        final trainScroll = find
            .descendant(
              of: find.byType(TrainPage),
              matching: find.byType(Scrollable),
            )
            .first;
        expect(tester.state<ScrollableState>(trainScroll).position.pixels, 0);
        expect(
          find.text('Your week is not available yet. Try again.'),
          findsNothing,
        );
      },
    );
  }

  testWidgets('opening another search cancels a pending week reveal', (
    tester,
  ) async {
    final gate = Completer<void>();
    final store = _heldStore(gate);
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });
    await pumpApp(
      tester,
      store: store,
      size: const Size(320, 568),
      textScale: 2,
    );
    await _askAndGo(tester, 'move training day', 'move-day');
    expect(find.text('Your week'), findsNothing);
    await tester.tap(heroButton(FsHeroActionKind.search));
    await tester.pumpAndSettle();
    gate.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HelpSearchPage.closeKey));
    await tester.pumpAndSettle();
    final trainScroll = find
        .descendant(
          of: find.byType(TrainPage),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(tester.state<ScrollableState>(trainScroll).position.pixels, 0);
  });

  testWidgets(
    'a search opened for an earlier store cannot navigate the replacement',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(heroButton(FsHeroActionKind.search));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(HelpSearchPage.queryKey),
        'move training day',
      );
      await tester.pumpAndSettle();
      await pumpApp(tester, store: LocalStore.inMemory(ownerId: 'other'));
      await tapVisible(tester, find.byKey(HelpSearchPage.goKey('move-day')));
      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.byType(TrainPage), findsNothing);
    },
  );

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
