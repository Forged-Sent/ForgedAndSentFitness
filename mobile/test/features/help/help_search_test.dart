import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/help/domain/help_catalog.dart';
import 'package:forged_and_sent/src/features/help/domain/help_search.dart';
import 'package:forged_and_sent/src/features/help/domain/spelling_fallback.dart';
import 'package:forged_and_sent/src/features/help/domain/help_topic.dart';

List<String> _ids(String query) => <String>[
  for (final topic in HelpSearch.search(query)) topic.id,
];

void main() {
  test('finds the built Train actions', () {
    for (final pair in <(String, String)>[
      ('move training day', 'move-day'),
      ('add warm up', 'warm-up-sets'),
      ('remove warm up', 'warm-up-sets'),
      ('reorder supersets', 'reorder-lifts'),
      ('choose alt', 'alternate-lift'),
    ]) {
      expect(_ids(pair.$1), contains(pair.$2), reason: pair.$1);
    }
  });
  test('one unambiguous edit of a bundled keyword can be suggested', () {
    for (final typo in ['jounral', 'jurnal', 'journnal', 'journel']) {
      expect(HelpSearch.search(typo), isEmpty, reason: typo);
      expect(HelpSearch.suggestSpelling(typo), 'journal', reason: typo);
    }
  });

  test(
    'short, malformed, unsupported and unrelated words have no suggestion',
    () {
      for (final query in [
        'jour',
        'journal',
        'journa',
        'jxxrnal',
        'jounral notes',
        'jounral!',
        '12345',
        '???',
        'weighn',
        'zqxvq',
      ]) {
        expect(HelpSearch.suggestSpelling(query), isNull, reason: query);
      }
    },
  );

  test(
    'distinct nearby keywords are ambiguous but repeated keywords are not',
    () {
      expect(SpellingFallback(['planer', 'planes']).correct('planet'), isNull);
      expect(
        SpellingFallback(['planer', 'planer']).correct('planet'),
        'planer',
      );
      expect(
        SpellingFallback(['planer', 'planetary']).correct('planet'),
        isNull,
      );
    },
  );
  test('bundled answers state only what the app does', () {
    String answer(String id) =>
        helpTopics.firstWhere((HelpTopic topic) => topic.id == id).answer;

    expect(answer('today'), contains('rest day'));
    expect(answer('rest-timer'), contains('does not start it'));
    expect(answer('rest-timer'), contains('superset'));
    expect(answer('finish-workout'), contains('earlier day'));
    expect(answer('journal'), isNot(contains('only you')));
    expect(answer('journal'), contains('Your journal is private.'));
    expect(answer('journal'), isNot(contains(RegExp(r'backup|server'))));
    expect(answer('devotional'), contains('ESV when it is available'));
  });

  test('searching for streak explains what keeps it going', () {
    final topic = HelpSearch.search('streak').first;
    expect(topic.destination, HelpDestination.today);
    expect(topic.answer, contains('consecutive days with the devotional done'));
  });

  test('rest timer finds the rest timer first', () {
    expect(_ids('rest timer').first, 'rest-timer');
    expect(_ids('Rest-Timer!').first, 'rest-timer');
    expect(_ids('timers').first, 'rest-timer');
  });

  test('devotional, journal and Settings find their pages first', () {
    expect(_ids('devotional').first, 'devotional');
    expect(_ids('journal').first, 'journal');
    expect(_ids('Settings').first, 'settings');
    expect(_ids('how do I write a journal entry').first, 'new-entry');
  });

  test('light and dark words find Appearance first', () {
    for (final query in <String>[
      'appearance',
      'theme',
      'dark mode',
      'light mode',
      'follow the phone',
      'match the phone',
      'matching the phone',
    ]) {
      expect(_ids(query).first, 'appearance', reason: query);
    }
  });

  test('Appearance and Points open distinct sections of Settings', () {
    HelpTarget target(String id) =>
        helpTopics.singleWhere((HelpTopic topic) => topic.id == id).target;

    expect(target('appearance'), (
      destination: HelpDestination.settings,
      section: HelpSection.appearance,
    ));
    expect(target('points'), (
      destination: HelpDestination.settings,
      section: HelpSection.previewPoints,
    ));
    expect(target('settings').section, isNull);
  });

  test('words typed so far already find the answer', () {
    expect(_ids('devo').first, 'devotional');
    expect(_ids('sett').first, 'settings');
  });

  test('an empty, blank or meaningless query finds nothing', () {
    expect(_ids(''), isEmpty);
    expect(_ids('   '), isEmpty);
    expect(_ids('the'), isEmpty);
    expect(_ids('a'), isEmpty);
    expect(_ids('!!!'), isEmpty);
  });

  test('nonsense finds nothing, and so does a page that is not built', () {
    expect(_ids('xyzzy plugh'), isEmpty);
    expect(_ids('rest xyzzy'), isEmpty);
    for (final notBuilt in <String>['fuel', 'board', 'rally', 'groups']) {
      expect(_ids(notBuilt), isEmpty, reason: notBuilt);
    }
  });

  test('never more than six answers', () {
    final many = <HelpTopic>[
      for (var i = 0; i < 8; i++)
        HelpTopic(
          id: 't$i',
          title: 'Alpha $i',
          answer: 'An answer.',
          place: 'Today',
          destination: HelpDestination.today,
          keywords: const <String>['alpha'],
        ),
    ];
    final found = HelpSearch.search('alpha', topics: many);
    expect(found, hasLength(6));
    expect(found.map((t) => t.id), <String>[
      't0',
      't1',
      't2',
      't3',
      't4',
      't5',
    ]);
  });

  test('a very long query does not fail', () {
    expect(HelpSearch.search('x' * 5000), isEmpty);
    expect(HelpSearch.search('${'rest ' * 100}timer'), isNotEmpty);
  });

  test('every suggestion finds an answer', () {
    expect(HelpSearch.suggestions.length, lessThanOrEqualTo(6));
    for (final suggestion in HelpSearch.suggestions) {
      expect(HelpSearch.search(suggestion), isNotEmpty, reason: suggestion);
    }
  });

  test('the catalog is well formed', () {
    final ids = helpTopics.map((t) => t.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    for (final topic in helpTopics) {
      expect(topic.title, isNotEmpty);
      expect(topic.answer, isNotEmpty);
      expect(topic.place, isNotEmpty);
      expect(topic.keywords, isNotEmpty);
    }
    // Every page the search can open has an answer that names it.
    expect(
      helpTopics.map((t) => t.destination).toSet(),
      HelpDestination.values.toSet(),
    );
  });
}
