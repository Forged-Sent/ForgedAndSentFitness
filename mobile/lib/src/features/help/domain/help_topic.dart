/// The built pages a help answer can open. The app layer maps each one to
/// its route, so this code knows nothing about routing or Flutter.
enum HelpDestination {
  today,
  devotional,
  journal,
  newJournalEntry,
  train,
  settings,
}

/// One answer in the help search: what a page or feature does, in a few
/// lines, and where "Take me there" goes.
final class HelpTopic {
  const HelpTopic({
    required this.id,
    required this.title,
    required this.answer,
    required this.place,
    required this.destination,
    required this.keywords,
  });

  /// Stable and unique. Widget keys and tests use it.
  final String id;

  final String title;

  /// The answer. Only what is built.
  final String answer;

  /// The page "Take me there" opens, named for him, for example "My journal".
  final String place;

  final HelpDestination destination;

  /// Words he might type for this answer.
  final List<String> keywords;
}
