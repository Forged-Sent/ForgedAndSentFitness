import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../design/fs_tokens.dart';
import '../features/help/domain/help_topic.dart';
import '../features/help/presentation/help_search_page.dart';
import '../features/help/presentation/help_section_anchor.dart';
import '../features/workout/presentation/train_view_model.dart';
import 'local_store.dart';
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
  final router = GoRouter.of(context);
  _pendingReveal[router]?.call();
  final source = router.state.uri;
  final sourceRoute = ModalRoute.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final store = container.read(localStoreProvider);
  var canceled = false;
  void watchNavigation() {
    if (router.state.uri != source) canceled = true;
  }

  final ownerChange = container.listen(localStoreProvider, (_, next) {
    if (!identical(store, next)) canceled = true;
  });
  router.routerDelegate.addListener(watchNavigation);
  final route = MaterialPageRoute<HelpTarget>(
    fullscreenDialog: true,
    builder: (BuildContext context) => const HelpSearchPage(),
  );
  final HelpTarget? target;
  try {
    target = await Navigator.of(context, rootNavigator: true).push(route);
    if (target == null) return;
    await route.completed;
  } finally {
    router.routerDelegate.removeListener(watchNavigation);
    ownerChange.close();
  }
  if (canceled ||
      !context.mounted ||
      sourceRoute?.isCurrent != true ||
      Navigator.of(context, rootNavigator: true).canPop() ||
      !_sameStore(context, container, store))
    return;
  _goTo(context, target, router, container, store);
}

bool _sameStore(
  BuildContext context,
  ProviderContainer container,
  LocalStore store,
) =>
    identical(ProviderScope.containerOf(context, listen: false), container) &&
    identical(container.read(localStoreProvider), store);

/// Opens [destination] without dropping what he left open.
///
/// A tab he left on a deeper page (an entry he was writing, a workout he was
/// logging) is reached with `goBranch` only, which keeps that tab's pages and
/// anything unsaved on them as they were, as a tap on the tab does. `go` would
/// replace that stack and lose his words, and the pages' own Back buttons
/// would do the same if the answer were pushed over them. So he is brought to
/// his open page, with a short notice if it differs from the answer. Back
/// goes through the pages he left.
/// A tab's first page is reached with `goBranch`. Only a page under a tab that
/// is at its first page is opened with `go`.
void _goTo(
  BuildContext context,
  HelpTarget target,
  GoRouter router,
  ProviderContainer container,
  LocalStore store,
) {
  final shell = StatefulNavigationShell.of(context);
  final path = helpDestinationPath(target.destination);
  final index = ShellDestinations.all.indexWhere(
    (ShellDestination tab) =>
        path == tab.path || path.startsWith('${tab.path}/'),
  );
  if (index < 0) return;
  final tab = ShellDestinations.all[index];
  final isTabRoot = path == tab.path;
  final navigator = shell.route.branches[index].navigatorKey.currentState;
  final keptPage = navigator?.canPop() ?? false;
  final sameTab = index == shell.currentIndex;
  final section = target.section;
  final onPage =
      (sameTab && router.state.uri.path == path && !keptPage) ||
      _branchShowsPath(navigator, path);
  if (keptPage && !onPage) {
    shell.goBranch(index);
    _notify(context, helpKeptPageNotice(tab.label));
    return;
  }
  if (isTabRoot || onPage) {
    shell.goBranch(index);
    if (sameTab && section == null) {
      final label = switch (target.destination) {
        HelpDestination.settings => 'Settings',
        HelpDestination.devotional => 'the reading',
        HelpDestination.journal => 'the journal',
        HelpDestination.newJournalEntry => 'the new entry',
        _ => tab.label,
      };
      _notify(context, helpAlreadyHereNotice(label));
    }
  } else {
    context.go(path);
  }
  if (section == null) return;
  _revealSection(context, router, container, store, path, section);
}

bool _branchShowsPath(NavigatorState? navigator, String path) {
  var matches = false;
  // The first predicate sees the top route. Always stop before popping it.
  // GoRouter keys these static declarative pages by their matched path.
  navigator?.popUntil((route) {
    final page = route.settings;
    matches = page is Page<Object?> && page.key == ValueKey<String>(path);
    return true;
  });
  return matches;
}

final _pendingReveal = Expando<VoidCallback>();

/// Scrolls to [section] once its page is drawn, if he is still on [path].
/// Your week also waits for the training plan to load.
void _revealSection(
  BuildContext context,
  GoRouter router,
  ProviderContainer container,
  LocalStore store,
  String path,
  HelpSection section,
) {
  _pendingReveal[router]?.call();
  final awaitsWeek = section == HelpSection.yourWeek;
  var closed = false;
  ProviderSubscription<AsyncValue<TrainView>>? viewSubscription;
  ProviderSubscription<LocalStore>? storeSubscription;
  Timer? timeout;
  late VoidCallback navigationChanged;
  bool current() =>
      context.mounted &&
      _sameStore(context, container, store) &&
      router.state.uri.path == path &&
      !Navigator.of(context, rootNavigator: true).canPop();
  void cancel() {
    if (closed) return;
    closed = true;
    timeout?.cancel();
    viewSubscription?.close();
    storeSubscription?.close();
    router.routerDelegate.removeListener(navigationChanged);
    _pendingReveal[router] = null;
  }

  void fail() {
    final show = current();
    cancel();
    if (show) _notify(context, 'Your week is not available yet. Try again.');
  }

  navigationChanged = () {
    if (!current()) cancel();
  };
  void schedule() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (closed) return;
      if (!current()) {
        cancel();
        return;
      }
      if (awaitsWeek) {
        final view = container.read(trainViewModelProvider);
        if (view.isLoading) return;
        if (view.hasError || view.value == null) {
          fail();
          return;
        }
      }
      // Looked up now: a page just opened registers its own key.
      final anchor = container
          .read(helpSectionKeysProvider)[section]!
          .currentContext;
      if (anchor == null) {
        if (!awaitsWeek) cancel();
        return;
      }
      if (ModalRoute.of(anchor)?.isCurrent != true ||
          !TickerMode.valuesOf(anchor).enabled) {
        cancel();
        return;
      }
      cancel();
      unawaited(Scrollable.ensureVisible(anchor));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  _pendingReveal[router] = cancel;
  router.routerDelegate.addListener(navigationChanged);
  storeSubscription = container.listen(localStoreProvider, (_, next) {
    if (!identical(store, next)) cancel();
  });
  if (awaitsWeek) {
    viewSubscription = container.listen(trainViewModelProvider, (_, next) {
      if (next.hasError && !next.isLoading) {
        fail();
        return;
      }
      if (!next.isLoading && next.value != null) schedule();
    });
    timeout = Timer(const Duration(seconds: 5), fail);
  }
  schedule();
}

// Deduplicate a repeat while the notice is visible or queued. Never
// remove an unrelated message, such as an error saving a draft.
final _helpNotices = Expando<Set<String>>();

void _showKeptPageNotice(
  ScaffoldMessengerState messenger,
  String notice,
  double bottom,
) {
  final notices = _helpNotices[messenger] ??= <String>{};
  if (notices.contains(notice)) return;
  final controller = messenger.showSnackBar(
    SnackBar(
      content: Text(notice),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
    ),
  );
  notices.add(notice);
  controller.closed.whenComplete(() {
    notices.remove(notice);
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
