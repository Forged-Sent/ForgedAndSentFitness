import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

import '../../support/fs_test_support.dart';

final Finder _query = find.byKey(HelpSearchPage.queryKey);

/// The "Take me there" buttons. The button draws its label in capitals.
final Finder _goButtons = find.text('TAKE ME THERE');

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

  testWidgets('rest timer opens Train', (tester) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'rest timer');
    expect(_goButtons, findsOneWidget);
    await _takeMeThere(tester, 'rest-timer');

    expect(_query, findsNothing);
    expect(find.byType(TrainPage), findsOneWidget);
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
    expect(find.text('Take me there'), findsNothing);

    await _ask(tester, '   ');
    expect(find.byKey(HelpSearchPage.noneKey), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('fs-help-suggestion-journal')),
      findsOneWidget,
    );

    await _ask(tester, '');
    expect(_goButtons, findsNothing);
    expect(find.text('Take me there'), findsNothing);
  });

  testWidgets('no more than six answers are shown', (tester) async {
    await pumpApp(tester);
    await _open(tester);
    await _ask(tester, 'e');
    await _ask(tester, 'workout');
    expect(_goButtons, findsAtLeastNWidgets(1));
    expect(_goButtons.evaluate().length, lessThanOrEqualTo(6));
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
