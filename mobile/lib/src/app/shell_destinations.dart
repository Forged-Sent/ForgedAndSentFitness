import 'package:flutter/foundation.dart';

import '../design/fs_hero_header.dart';
import '../design/fs_icons.dart';
import '../core/local_date.dart';

/// One of the six top-level pages.
@immutable
class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.path,
    required this.icon,
    required this.title,
    required this.kicker,
    required this.actions,
  });

  /// The word under the tab's icon.
  final String label;

  /// The tab's root location.
  final String path;

  final FsIconData icon;

  /// The page's hero title. Not always the tab's label: the Board tab opens
  /// on "Standings".
  final String title;

  /// The small caps line above the title.
  final String kicker;

  /// The round buttons the prototype shows in this page's header. They do
  /// nothing yet, except Today's profile button, which the Today page wires
  /// to Settings itself.
  final List<FsHeroAction> actions;
}

const List<FsHeroAction> _standardActions = <FsHeroAction>[
  FsHeroAction(FsHeroActionKind.search, label: 'Search how the app works'),
  FsHeroAction(FsHeroActionKind.help, label: 'How this page works'),
  FsHeroAction(FsHeroActionKind.journal, label: 'New journal entry'),
  FsHeroAction(FsHeroActionKind.tags, label: 'Tags'),
  FsHeroAction(FsHeroActionKind.profile, label: 'Your profile'),
];

const List<FsHeroAction> _walkActions = <FsHeroAction>[
  FsHeroAction(FsHeroActionKind.journal, label: 'New journal entry'),
  FsHeroAction(FsHeroActionKind.tags, label: 'Tags'),
  FsHeroAction(FsHeroActionKind.profile, label: 'Your profile'),
];

/// The six tabs, in order. Decision Q1: v254's layout and navigation
/// (`versions/app-v254.html` at `3ff4a6f`, the `.tabbar` at line 2665).
/// Titles and small caps lines are each page's header text in that file.
abstract final class ShellDestinations {
  static const String todayPath = '/today';

  /// Today's reading, opened from the devotional box.
  static const String devotionalPath = '/today/devotional';

  /// Settings, opened from the round profile button in Today's header.
  static const String settingsPath = '/today/settings';

  /// His creed, opened from the My Mission box. The address never holds it.
  static const String creedPath = '/today/creed';

  /// His private journal under Today, opened from the reading, Settings and
  /// the pen in Today's header. The Walk tab ([walkPath]) is the same
  /// journal.
  static const String journalPath = '/today/journal';

  /// The Walk tab. Since build step S2 it opens his private journal.
  static const String walkPath = '/walk';

  /// Start from the Journal list under Today. Back returns to that list.
  static const String journalNewPath = '/today/journal/new';

  /// The pen on Today goes straight to the editor. Back returns to Today.
  static const String journalPenPath = '/today/journal-new';

  /// One journal entry, open to be changed.
  static String journalEntryPath(String entryId) =>
      '/today/journal/entry/${Uri.encodeComponent(entryId)}';

  /// The developer status page, opened from Settings.
  static const String statusPath = '/today/settings/status';

  static const ShellDestination today = ShellDestination(
    label: 'Today',
    path: todayPath,
    icon: FsIcons.today,
    title: 'Today’s Mission',
    // Today shows the date here instead.
    kicker: '',
    actions: _standardActions,
  );

  static const String trainPath = '/train';

  /// The workout page of one local day, under Train. [isoDay] is the day as
  /// `YYYY-MM-DD`.
  static String workoutPath(String isoDay, {String? sessionId}) =>
      _withSession('$trainPath/workout/$isoDay', sessionId);

  // The optional opaque id selects a workout. Never copy the title,
  // journal contents or unrelated query parameters into a new location.
  static String _withSession(String path, String? sessionId) =>
      sessionId == null
      ? path
      : Uri(path: path, queryParameters: {'session': sessionId}).toString();

  /// The page of one workout of [day] by its id: a day can hold more than
  /// one.
  static String sessionPath(LocalDate day, String sessionId) =>
      workoutPath(day.iso, sessionId: sessionId);

  /// A new journal entry about the finished workout of that day.
  static String writeAboutPath(String isoDay, {String? sessionId}) =>
      _withSession('${workoutPath(isoDay)}/write', sessionId);

  static const ShellDestination train = ShellDestination(
    label: 'Train',
    path: trainPath,
    icon: FsIcons.train,
    title: 'Train',
    kicker: 'Strength is for serving',
    actions: _standardActions,
  );

  static const List<ShellDestination> all = <ShellDestination>[
    today,
    ShellDestination(
      label: 'Fuel',
      path: '/fuel',
      icon: FsIcons.fuel,
      title: 'Fuel',
      kicker: 'Stewardship of the body',
      actions: _standardActions,
    ),
    train,
    ShellDestination(
      label: 'Walk',
      path: walkPath,
      icon: FsIcons.walk,
      title: 'Walk',
      kicker: 'Walk with your brothers',
      actions: _walkActions,
    ),
    ShellDestination(
      label: 'Board',
      path: '/board',
      icon: FsIcons.board,
      title: 'Standings',
      kicker: 'Carry each other',
      actions: _standardActions,
    ),
    ShellDestination(
      label: 'Rally',
      path: '/rally',
      icon: FsIcons.rally,
      title: 'Rally',
      kicker: 'Encourage a brother',
      actions: _standardActions,
    ),
  ];
}
