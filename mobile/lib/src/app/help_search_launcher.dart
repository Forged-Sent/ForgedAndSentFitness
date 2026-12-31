import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../design/fs_tokens.dart';
import '../features/help/domain/help_topic.dart';
import '../features/help/presentation/help_search_page.dart';
import 'shell_destinations.dart';

/// The route of each page the help search can open. Every one is built.
String helpDestinationPath(HelpDestination destination) =>
    switch (destination) {
      HelpDestination.today => ShellDestinations.todayPath,
      HelpDestination.devotional => ShellDestinations.devotionalPath,
      HelpDestination.journal => ShellDestinations.journalPath,
      HelpDestination.newJournalEntry => ShellDestinations.journalNewPath,
      HelpDestination.train => ShellDestinations.trainPath,
      HelpDestination.settings => ShellDestinations.settingsPath,
    };

/// Opens the help search over the whole app (the round search button in a
/// page header), and goes where he asks.
///
/// The page is pushed with no name and no arguments, so no address changes
/// and nothing he types leaves the page. It is a new page each time, so the
/// next opening is empty. Back and Close return null and change nothing.
Future<void> openHelpSearch(BuildContext context) async {
  final route = MaterialPageRoute<HelpDestination>(
    fullscreenDialog: true,
    builder: (BuildContext context) => const HelpSearchPage(),
  );
  final destination = await Navigator.of(
    context,
    rootNavigator: true,
  ).push<HelpDestination>(route);
  if (destination == null) return;
  // Let the search Scaffold leave before showing a notice on the tab.
  await route.completed;
  if (!context.mounted) return;
  _goTo(context, destination);
}

/// Opens [destination] without dropping what he left open.
///
/// A tab he left on a deeper page (an entry he was writing, a workout he was
/// logging) is reached with `goBranch` only, which keeps that tab's pages and
/// anything unsaved on them as they were, as a tap on the tab does. `go` would
/// replace that stack and lose his words, and the pages' own Back buttons
/// would do the same if the answer were pushed over them. So he is brought to
/// his open page with a short notice, and Back goes through the pages he left.
/// A tab's first page is reached with `goBranch`. Only a page under a tab that
/// is at its first page is opened with `go`.
void _goTo(BuildContext context, HelpDestination destination) {
  final shell = StatefulNavigationShell.of(context);
  final path = helpDestinationPath(destination);
  final index = ShellDestinations.all.indexWhere(
    (ShellDestination tab) =>
        path == tab.path || path.startsWith('${tab.path}/'),
  );
  if (index < 0) return;
  final tab = ShellDestinations.all[index];
  final isTabRoot = path == tab.path;
  final keptPage =
      shell.route.branches[index].navigatorKey.currentState?.canPop() ?? false;
  if (keptPage) {
    shell.goBranch(index);
    _notify(context, helpKeptPageNotice(tab.label));
  } else if (isTabRoot && index == shell.currentIndex) {
    // He asked for the tab he is on. Nothing changes, so say so.
    shell.goBranch(index);
    _notify(context, helpAlreadyHereNotice(tab.label));
  } else if (isTabRoot) {
    shell.goBranch(index);
  } else {
    context.go(path);
  }
}

// Deduplicate a repeat while the notice is visible or queued. Never
// remove an unrelated message, such as an error saving a draft.
final _helpNotice = Expando<String>();

void _showKeptPageNotice(
  ScaffoldMessengerState messenger,
  String notice,
  double bottom,
) {
  if (_helpNotice[messenger] == notice) return;
  final controller = messenger.showSnackBar(
    SnackBar(
      content: Text(notice),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
    ),
  );
  _helpNotice[messenger] = notice;
  controller.closed.whenComplete(() {
    if (_helpNotice[messenger] == notice) _helpNotice[messenger] = null;
  });
}

/// What the help search says when the tab named [tabLabel] has a page he left
/// open: that page is kept, and he is back on it instead of on the answer.
String helpKeptPageNotice(String tabLabel) =>
    'Your open $tabLabel page is kept as you left it. '
    'Close it to open another.';

/// What the help search says when he asks for the page of the tab he is
/// already on, at its first page.
String helpAlreadyHereNotice(String tabLabel) =>
    'You are already on $tabLabel.';

/// Shows [notice] above the tab bar, once while it is visible or queued.
void _notify(BuildContext context, String notice) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final bottom =
      FsSizes.tabBar +
      MediaQueryData.fromView(View.of(context)).padding.bottom +
      12;
  _showKeptPageNotice(messenger, notice, bottom);
}
