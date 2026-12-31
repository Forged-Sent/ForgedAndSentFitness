import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:forged_and_sent/src/features/help/domain/help_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/help/domain/help_search.dart';
import 'package:forged_and_sent/src/features/help/domain/help_topic.dart';
import 'package:forged_and_sent/src/features/help/presentation/help_search_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

import '../../support/fs_test_support.dart';

final Finder _query = find.byKey(HelpSearchPage.queryKey);

/// The "Take me there" buttons. The button draws its label in capitals.
final Finder _goButtons = find.text('TAKE ME THERE');

bool _keyStarts(Widget widget, String prefix) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith(prefix);
}

/// Every answer card and every go button, found by key so that a change of
/// capitalisation in a label cannot hide one.
final Finder _answerCards = find.byWidgetPredicate(
  (Widget widget) => _keyStarts(widget, 'fs-help-answer-'),
);
final Finder _goKeys = find.byWidgetPredicate(
  (Widget widget) => _keyStarts(widget, 'fs-help-go-'),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(heroButton(FsHeroActionKind.search));
  await tester.pumpAndSettle();
}

Future<void> _ask(WidgetTester tester, String text) async {
  await tester.enterText(_query, text);
  await tester.pumpAndSettle();
}

Future<void> _takeMeThere(WidgetTester tester, String topicId) async {
  await tester.tap(find.byKey(HelpSearchPage.goKey(topicId)));
  await tester.pumpAndSettle();
}

/// The place the answer with [topicId] opens, as the page words it.
String _placeOf(String topicId) => HelpSearch.search(
  topicId.replaceAll('-', ' '),
).firstWhere((HelpTopic topic) => topic.id == topicId).place;

String _typed(WidgetTester tester) =>
    tester.widget<TextField>(_query).controller!.text;

void main() {
  setUpAll(loadAppFonts);

  final browse = find.byKey(const ValueKey('fs-browse-help'));
  final clear = find.byKey(const ValueKey('fs-help-clear'));
  Finder topicName(String id) => find.byKey(ValueKey('fs-topic-name-$id'));

  testWidgets(
    'keyboard selection lands on the answer and Tab reaches its action',
    (tester) async {
      await pumpApp(tester, size: const Size(320, 568), textScale: 1.6);
      await _open(tester);
      await tapVisible(tester, browse);
      final first = tester.widget<ListTile>(find.byType(ListTile).first);
      final topic = helpTopics.singleWhere(
        (e) => first.key == ValueKey('fs-topic-name-${e.id}'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        Focus.of(
          tester.element(
            find.descendant(
              of: topicName(topic.id),
              matching: find.text(topic.title),
            ),
          ),
        ).hasFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_typed(tester), topic.title);
      final heading = find.descendant(
        of: _answerCards,
        matching: find.text(topic.title),
      );
      expect(heading.hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(heading)).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(_goButtons)).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(HelpSearchPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an unavailable browse shortcut cannot cover search results', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    final open = tester.widget<FsButton>(browse).onPressed!;
    await _ask(tester, 'journal');
    expect(browse, findsNothing);
    open();
    await tester.pumpAndSettle();
    expect(topicName('journal'), findsNothing);
    expect(_typed(tester), 'journal');
    expect(_answerCards, findsWidgets);
  });

  testWidgets('closed pickers and old buttons cannot change a later choice', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    final open = tester.widget<FsButton>(browse).onPressed!;
    await tapVisible(tester, browse);
    final old = tester.widget<ListTile>(topicName('journal')).onTap!;
    await tapVisible(tester, topicName('move-day'));
    final go = tester.widget<FsButton>(_goKeys).onPressed!;
    await tapVisible(tester, browse);
    await tapVisible(tester, topicName('rest-timer'));
    old();
    go();
    await tester.pumpAndSettle();
    expect(find.byKey(HelpSearchPage.goKey('rest-timer')), findsOneWidget);
    await tapVisible(tester, find.byKey(HelpSearchPage.closeKey));
    await _open(tester);
    old();
    open();
    await tester.pumpAndSettle();
    expect(topicName('journal'), findsNothing);
    expect(_typed(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('browse each title without typing and open exactly its answer', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    for (final topic in helpTopics) {
      await tapVisible(tester, browse);
      expect(_answerCards, findsNothing);
      for (final item in helpTopics) {
        expect(topicName(item.id), findsOneWidget, reason: item.title);
      }
      await tapVisible(tester, topicName(topic.id));
      expect(_typed(tester), topic.title);
      expect(_answerCards, findsOneWidget);
      expect(find.byKey(HelpSearchPage.goKey(topic.id)), findsOneWidget);
      expect(find.text(topic.answer), findsOneWidget);
      await tapVisible(tester, clear);
      expect(_typed(tester), isEmpty);
    }
  });

  testWidgets(
    'cancel restores a miss and editing a selection runs a fresh search',
    (tester) async {
      await pumpApp(tester);
      await _open(tester);
      await _ask(tester, 'jounral');
      await tapVisible(tester, browse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_typed(tester), 'jounral');
      expect(find.byKey(HelpSearchPage.noneKey), findsOneWidget);
      await tapVisible(tester, browse);
      await tapVisible(tester, topicName('journal'));
      expect(_answerCards, findsOneWidget);
      await _ask(tester, 'rest timer');
      expect(find.byKey(HelpSearchPage.goKey('rest-timer')), findsOneWidget);
      expect(find.byKey(HelpSearchPage.goKey('journal')), findsNothing);
      await tapVisible(tester, find.byKey(HelpSearchPage.closeKey));
      await _open(tester);
      expect(_typed(tester), isEmpty);
      expect(_answerCards, findsNothing);
    },
  );

  testWidgets(
    'open Train from a topic when large text and the keyboard share a small screen',
    (tester) async {
      await pumpApp(tester, size: const Size(320, 568), textScale: 3.12);
      await _open(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tapVisible(tester, browse);
      await tapVisible(tester, topicName('move-day'));
      expect(_typed(tester), 'Move a training day');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(HelpSearchPage.goKey('move-day')));
      expect(find.byType(TrainPage), findsOneWidget);
      expect(find.text('Your week').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Help offers a typo correction and waits for Take me there', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 2);
    await _open(tester);
    await _ask(tester, 'jounral');
    final suggestion = find.bySemanticsLabel('Did you mean journal?');
    expect(_typed(tester), 'jounral');
    expect(_goButtons, findsNothing);
    await tapVisible(tester, suggestion);
    expect(_typed(tester), 'journal');
    expect(find.byType(HelpSearchPage), findsOneWidget);
    final next = find.byKey(HelpSearchPage.goKey('journal'));
    await tapVisible(tester, next);
    expect(find.byType(JournalPage), findsOneWidget);
  });

  testWidgets('the search button opens a search with suggestions', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);

    expect(_query, findsOneWidget);
    for (final suggestion in <String>[
      'rest timer',
      'devotional',
      'journal',
      'Settings',
    ]) {
      expect(
        find.byKey(ValueKey<String>('fs-help-suggestion-$suggestion')),
        findsOneWidget,
      );
    }
    // The box asks the keyboard for no suggestions and no learning.
    final field = tester.widget<TextField>(_query);
    expect(field.enableSuggestions, isFalse);
    expect(field.autocorrect, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
  });

  testWidgets('a suggestion fills the box and shows its answer', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('fs-help-suggestion-rest timer')),
    );
    await tester.pumpAndSettle();

    expect(_typed(tester), 'rest timer');
    expect(
      find.byKey(const ValueKey<String>('fs-help-answer-rest-timer')),
      findsOneWidget,
    );
  });

  testWidgets('rest timer directs him to Train before he chooses a workout', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await _open(tester);
    await _ask(tester, 'rest timer');
    expect(_goButtons, findsOneWidget);
    expect(
      find.textContaining('On Train, tap an available workout for today.'),
      findsOneWidget,
    );
    await _takeMeThere(tester, 'rest-timer');

    expect(_query, findsNothing);
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(WorkoutPage), findsNothing);

    await openTodaysWorkout(tester);
    expect(find.text('PRAY, THEN TRAIN'), findsOneWidget);
    await startWorkout(tester);
    final startRest = find.byKey(const ValueKey<String>('fs-rest-go-0'));
    await showOnWorkoutPage(tester, startRest);
    expect(tester.widget<FsButton>(startRest).label, 'Start');
  });

  testWidgets('devotional, journal and Settings open their pages', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'devotional');
    await _takeMeThere(tester, 'devotional');
    expect(find.byType(DevotionalPage), findsOneWidget);

    await systemBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);
    await _open(tester);
    await _ask(tester, 'journal');
    await _takeMeThere(tester, 'journal');
    expect(find.byType(JournalPage), findsOneWidget);

    await systemBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);
    await _open(tester);
    await _ask(tester, 'Settings');
    await _takeMeThere(tester, 'settings');
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('a new journal entry opens empty and saves nothing', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'new entry');
    await _takeMeThere(tester, 'new-entry');

    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(tester.widget<TextField>(entryBox).controller!.text, isEmpty);
  });

  testWidgets('the search opens from Train too', (tester) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'rest timer');
    await _takeMeThere(tester, 'rest-timer');
    expect(find.byType(TrainPage), findsOneWidget);

    await _open(tester);
    await _ask(tester, 'Settings');
    await _takeMeThere(tester, 'settings');
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('nonsense and empty queries say what to try', (tester) async {
    await pumpApp(tester);
    await _open(tester);

    await _ask(tester, 'xyzzy');
    expect(_goButtons, findsNothing);
    expect(find.byKey(HelpSearchPage.noneKey), findsOneWidget);
    expect(_answerCards, findsNothing);
    expect(_goKeys, findsNothing);

    await _ask(tester, '   ');
    expect(find.byKey(HelpSearchPage.noneKey), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('fs-help-suggestion-journal')),
      findsOneWidget,
    );

    await _ask(tester, '');
    expect(_goButtons, findsNothing);
    expect(_answerCards, findsNothing);
    expect(_goKeys, findsNothing);
  });

  testWidgets('a broad word shows only its real answers', (tester) async {
    // Give every answer room to mount in the lazy list before counting.
    await pumpApp(tester, size: const Size(390, 1800));
    await _open(tester);
    await _ask(tester, 'workout');
    // Few real answers match, so this checks the page shows exactly what the
    // search finds. The six-answer cap is proved in the domain test.
    final real = HelpSearch.search('workout');
    expect(real, isNotEmpty);
    expect(_answerCards, findsNWidgets(real.length));
    expect(_goKeys, findsNWidgets(real.length));
    expect(_goButtons, findsNWidgets(real.length));
    expect(real.length, lessThanOrEqualTo(HelpSearch.maxResults));
  });

  testWidgets('system Back closes, and the next opening is empty', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'rest timer');
    expect(_typed(tester), 'rest timer');

    await systemBack(tester);
    expect(_query, findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);

    await _open(tester);
    expect(_typed(tester), isEmpty);
    expect(
      find.byKey(const ValueKey<String>('fs-help-answer-rest-timer')),
      findsNothing,
    );
  });

  testWidgets('Close leaves the page where it was, and nothing is kept', (
    tester,
  ) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'journal');
    await tester.tap(find.byKey(HelpSearchPage.closeKey));
    await tester.pumpAndSettle();

    expect(_query, findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
    await _open(tester);
    expect(_typed(tester), isEmpty);
  });

  testWidgets('large text leaves search reachable above the keyboard', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 3.12);
    await _open(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final viewport = find.descendant(
      of: find.byType(HelpSearchPage),
      matching: find.byType(SingleChildScrollView),
    );
    expect(tester.getSize(viewport).height, greaterThan(0));
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.ensureVisible(_query);
    await tester.pumpAndSettle();
    expect(_query.hitTestable(), findsOneWidget);
    await _ask(tester, 'rest timer');
    final go = find.byKey(HelpSearchPage.goKey('rest-timer'));
    final scroll = find
        .descendant(of: viewport, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(go, 120, scrollable: scroll);
    await tester.pumpAndSettle();
    expect(go.hitTestable(), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.ensureVisible(find.byKey(HelpSearchPage.queryKey));
    await tester.pumpAndSettle();
    await _ask(tester, 'unmatched phrase');
    final none = find.byKey(HelpSearchPage.noneKey);
    await tester.scrollUntilVisible(none, 100, scrollable: scroll);
    await tester.pumpAndSettle();
    expect(none.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    final close = find.byKey(HelpSearchPage.closeKey);
    tester.state<ScrollableState>(scroll).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.byType(HelpSearchPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);

    // Closing the route hides the real keyboard. The test controls its
    // inset, so restore the full viewport before reopening Search.
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await _open(tester);
    expect(_typed(tester), isEmpty);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await systemBack(tester);
    expect(find.byType(HelpSearchPage), findsNothing);
  });

  testWidgets('large text in the light theme lays out without error', (
    tester,
  ) async {
    await pumpApp(tester, textScale: 2, themeMode: ThemeMode.light);
    await _open(tester);
    await _ask(tester, 'journal');
    expect(find.byKey(HelpSearchPage.goKey('journal')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the button is named for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    // The round button stands in for its glyph and offers a tap, which is
    // all the app gives it. Focus is not part of what the app offers.
    expect(
      tester.getSemantics(heroButton(FsHeroActionKind.search)),
      isSemantics(
        label: 'Search how the app works',
        isButton: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  for (final (tabName, kicker) in [
    ('Train', 'Strength is for serving'),
    ('Fuel', 'Stewardship of the body'),
  ]) {
    testWidgets('the single Search action is isolated in the $tabName hero', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await pumpApp(tester);
        await openTab(tester, tabName);
        final button = heroButton(FsHeroActionKind.search);
        final node = tester.getSemantics(button);
        expect(
          node,
          isSemantics(
            label: 'Search how the app works',
            isButton: true,
            hasTapAction: true,
          ),
        );
        expect(node.rect.size, const Size(48, 48));
        expect(node.rect.size, tester.getSize(button));
        expect(
          find.bySemanticsLabel('Search how the app works'),
          findsOneWidget,
        );
        final title = tester.getSemantics(
          find.descendant(
            of: find.byType(FsHeroHeader),
            matching: find.text(tabName.toUpperCase()),
          ),
        );
        expect(title.label, contains(tabName));
        expect(
          title.getSemanticsData().hasAction(SemanticsAction.tap),
          isFalse,
        );
        final kickerNode = tester.getSemantics(find.text(kicker.toUpperCase()));
        expect(
          kickerNode.getSemanticsData().hasAction(SemanticsAction.tap),
          isFalse,
        );
        for (final label in [
          'How this page works',
          'New journal entry',
          'Tags',
          'Your profile',
        ]) {
          expect(find.bySemanticsLabel(label), findsNothing);
        }
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(find.byType(HelpSearchPage), findsOneWidget);
      } finally {
        handle.dispose();
      }
    });
  }

  testWidgets('an answer button is named for a screen reader with its place', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'rest timer');
    final place = _placeOf('rest-timer');
    final go = tester.getSemantics(
      find.byKey(HelpSearchPage.goKey('rest-timer')),
    );
    // The button is spoken on its own: its label is the action and its
    // place, and none of the answer's paragraph.
    expect(go.label, 'Take me there: $place');
    expect(
      go,
      isSemantics(
        label: 'Take me there: $place',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    // And the answer's words are not spoken as part of the button.
    expect(
      tester.getSemantics(find.text('Opens $place')).label,
      isNot(contains('Take me there')),
    );
    handle.dispose();
  });
}
