import '../../../core/local_date.dart';
import 'journal_entry.dart';

/// The Sabbath self-check, "Be watchful": three questions about his week,
/// whose answers are one private entry in his journal.
abstract final class SelfCheck {
  /// What the entry answers, kept with it as the reading's question is with
  /// an entry written under a reading, and shown above its box.
  static const String prompt = 'Sabbath self-check';

  /// The prototype's three questions (`WATCH_Q` in v254).
  static const List<String> questions = <String>[
    'Where was I weak this week?',
    'What is pulling at me?',
    'Where did I see God?',
  ];

  /// How much one box takes. The three together, with their questions, stay
  /// under [JournalText.maxLength], so a full self-check always saves.
  static const int answerLength = 1200;

  /// The entry's text: each question he answered with his answer under it,
  /// in the questions' order. Null if he answered none.
  static String? entryText(List<String> answers) {
    final parts = <String>[
      for (final (i, question) in questions.indexed)
        if (answers[i].trim().isNotEmpty) '$question\n${answers[i].trim()}',
    ];
    return parts.isEmpty ? null : JournalText.clean(parts.join('\n\n'));
  }

  /// Whether [entries] holds the self-check of [day]: an entry that was
  /// first written there, whatever he has changed in it since.
  static bool doneOn(Iterable<JournalEntry> entries, LocalDate day) => entries
      .any((entry) => entry.day == day && entry.source == JournalSource.watch);
}
