import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/local_date.dart';
import '../design/fs_shell.dart';
import '../features/devotional/presentation/devotional_page.dart';
import '../features/journal/presentation/journal_entry_page.dart';
import '../features/journal/presentation/journal_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/today/presentation/today_page.dart';
import '../features/workout/presentation/train_page.dart';
import '../features/workout/presentation/workout_page.dart';
import 'forged_sent_app.dart';
import 'shell_destinations.dart';
import 'tab_pages.dart';

/// The app's routes: six tabs, each with its own stack, inside [FsShell].
///
/// `StatefulShellRoute.indexedStack` keeps every tab's pages alive, so a tab
/// is where the member left it, scroll position included, when he comes back
/// to it. Android's system back pops the current tab's stack.
///
/// Today has three pages under it: the day's reading, the private journal
/// (with a page for one entry) and Settings. The developer's build status
/// page is under Settings. Train has one: a day's workout, at
/// `/train/workout/2026-11-13`.
///
/// The Walk tab is the same journal (the maintainer's decision of
/// 2026-11-17: the journal lives on Walk, as in v254, without the Brothers
/// and Prayers parts until they exist). It is the same pages over the same
/// entries, in the Walk tab's own stack.
///
/// If a start-up check failed, the app opens on the status page so the
/// reason is on screen. It never falls back to a cloud connection.
GoRouter buildFsRouter({
  required String mode,
  required String? startupError,
  required bool storageFailed,
  required ScrollController trainScroll,
}) {
  final destinations = <FsShellDestination>[
    for (final destination in ShellDestinations.all)
      FsShellDestination(label: destination.label, icon: destination.icon),
  ];

  return GoRouter(
    initialLocation: startupError == null && !storageFailed
        ? ShellDestinations.todayPath
        : ShellDestinations.statusPath,
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) {
              return FsShell(
                destinations: destinations,
                currentIndex: navigationShell.currentIndex,
                // Tapping the tab he is already on returns it to its first
                // page, unless the page he is on is holding him there.
                onSelect: (int index) {
                  final current = index == navigationShell.currentIndex;
                  if (current &&
                      _topPageHoldsHim(
                        navigationShell.route.branches[index].navigatorKey,
                      )) {
                    return;
                  }
                  navigationShell.goBranch(index, initialLocation: current);
                },
                child: navigationShell,
              );
            },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: ShellDestinations.todayPath,
                builder: (BuildContext context, GoRouterState state) {
                  return TodayPage(
                    onOpenDevotional: () =>
                        context.go(ShellDestinations.devotionalPath),
                    onOpenSettings: () =>
                        context.go(ShellDestinations.settingsPath),
                    onOpenTrain: () => _openTrain(context),
                    onNewJournalEntry: () =>
                        context.go(ShellDestinations.journalNewPath),
                  );
                },
                routes: <RouteBase>[
                  GoRoute(
                    path: 'devotional',
                    builder: (BuildContext context, GoRouterState state) {
                      return DevotionalPage(
                        onBack: () => context.go(ShellDestinations.todayPath),
                        onOpenJournal: () =>
                            context.go(ShellDestinations.journalPath),
                      );
                    },
                  ),
                  _journalRoute(
                    path: 'journal',
                    location: ShellDestinations.journalPath,
                    backTo: ShellDestinations.todayPath,
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (BuildContext context, GoRouterState state) {
                      return SettingsPage(
                        onBack: () => context.go(ShellDestinations.todayPath),
                        onOpenStatus: () =>
                            context.go(ShellDestinations.statusPath),
                        onOpenJournal: () =>
                            context.go(ShellDestinations.journalPath),
                      );
                    },
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'status',
                        builder: (BuildContext context, GoRouterState state) {
                          return FoundationHomeScreen(
                            mode: mode,
                            startupError: startupError,
                            storageFailed: storageFailed,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          for (final destination in ShellDestinations.all.skip(1))
            if (destination == ShellDestinations.train)
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: ShellDestinations.trainPath,
                    builder: (BuildContext context, GoRouterState state) {
                      return TrainPage(
                        scrollController: trainScroll,
                        onOpenWorkout: (LocalDate day) =>
                            context.go(ShellDestinations.workoutPath(day.iso)),
                        onOpenSession: (LocalDate day, String sessionId) =>
                            context.go(
                              ShellDestinations.sessionPath(day, sessionId),
                            ),
                        onFinishWorkout: (FinishNowRequest request) =>
                            context.go(
                              ShellDestinations.sessionPath(
                                request.day,
                                request.sessionId,
                              ),
                              extra: request,
                            ),
                      );
                    },
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'workout/:day',
                        // A link with anything but a real date goes to Train.
                        redirect: (BuildContext context, GoRouterState state) {
                          try {
                            LocalDate.parse(state.pathParameters['day'] ?? '');
                            return null;
                          } on FormatException {
                            return ShellDestinations.trainPath;
                          }
                        },
                        builder: (BuildContext context, GoRouterState state) {
                          final day = LocalDate.parse(
                            state.pathParameters['day']!,
                          );
                          final sessionId =
                              state.uri.queryParameters['session'];
                          return WorkoutPage(
                            // One page per day and workout: its state never
                            // carries over to another workout.
                            key: ValueKey<(String, String?)>((
                              day.iso,
                              sessionId,
                            )),
                            day: day,
                            sessionId: sessionId,
                            onBack: () =>
                                context.go(ShellDestinations.trainPath),
                            // "Finish now" on Train's card, and only that.
                            finishNow: switch (state.extra) {
                              final FinishNowRequest request => request,
                              _ => null,
                            },
                            onWriteAbout: (AboutWorkout about) => context.go(
                              ShellDestinations.writeAboutPath(
                                day.iso,
                                sessionId: sessionId,
                              ),
                              extra: about,
                            ),
                            wroteAboutIt: switch (state.extra) {
                              final WroteAboutWorkout wrote => wrote,
                              _ => null,
                            },
                          );
                        },
                        routes: <RouteBase>[
                          // A new journal entry about the finished workout.
                          // Under the workout, so that Back, Close and a
                          // save all return to it, and an entry left open
                          // on the Journal page is not touched.
                          GoRoute(
                            path: _writePath,
                            name: _writePath,
                            // The workout's day and title come with the tap,
                            // never in the address. Without them there is
                            // nothing to write about here.
                            redirect:
                                (BuildContext context, GoRouterState state) =>
                                    state.extra is AboutWorkout
                                    ? null
                                    : _workoutLocation(state),
                            builder:
                                (BuildContext context, GoRouterState state) {
                                  final workout = _workoutLocation(state);
                                  return JournalEntryPage(
                                    about: state.extra! as AboutWorkout,
                                    onDone: () => context.go(workout),
                                    onSaved: (String entryId) => context.go(
                                      workout,
                                      extra: WroteAboutWorkout(entryId),
                                    ),
                                  );
                                },
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              )
            else
              StatefulShellBranch(
                routes: <RouteBase>[
                  if (destination.path == ShellDestinations.walkPath)
                    // A tab's first page has nowhere to go back to.
                    _journalRoute(
                      path: ShellDestinations.walkPath,
                      location: ShellDestinations.walkPath,
                      backTo: null,
                    )
                  else
                    GoRoute(
                      path: destination.path,
                      builder: (BuildContext context, GoRouterState state) {
                        return TabPlaceholderPage(destination: destination);
                      },
                    ),
                ],
              ),
        ],
      ),
    ],
  );
}

/// True when the page on top of this tab's stack will not let Back leave it:
/// a `PopEntry` there says so, as the journal's entry page does while a save
/// or a delete is on its way (`StayWhileBusy`). Returning the tab to its first
/// page would close that page as surely as Back, so the tab tap waits as Back
/// does. If it did not, a save that then failed would find no page to keep his
/// words or to tell him.
bool _topPageHoldsHim(GlobalKey<NavigatorState> tab) {
  return _topRoute(tab)?.popDisposition == RoutePopDisposition.doNotPop;
}

Route<dynamic>? _topRoute(GlobalKey<NavigatorState> navigator) {
  Route<dynamic>? top;
  // Reads the top page and removes nothing: the test is true at once.
  navigator.currentState?.popUntil((Route<dynamic> route) {
    top = route;
    return true;
  });
  return top;
}

/// Opens today's reading: he tapped the morning devotional's reminder.
///
/// The app may have been in the background with a journal entry open under
/// Today, and leaving that page keeps nothing of what he typed. So where an
/// entry is open there, or a page is holding him, he is brought to it
/// instead. The reading is one Back away.
void openTodaysReading(GoRouter router) {
  final shell = router.configuration.routes.first as StatefulShellRoute;
  final today = shell.branches.first.navigatorKey;
  final top = _topRoute(today);
  final here = today.currentContext;
  final entryOpen = _entryPaths.contains(top?.settings.name);
  if (here != null && (entryOpen || _topPageHoldsHim(today))) {
    StatefulNavigationShell.of(here).goBranch(0);
  } else {
    router.go(ShellDestinations.devotionalPath);
  }
}

/// Returns true when Train's first page was opened. A deferred reminder can
/// be tried again after the editor or dialog has closed.
bool openTrainFromReminder(GoRouter router) {
  final delegate = router.routerDelegate;
  if (_topRoute(delegate.navigatorKey) is PopupRoute<dynamic>) return false;

  final shell = router.configuration.routes.first as StatefulShellRoute;
  final path = delegate.currentConfiguration.uri.path;
  final current = ShellDestinations.all.indexWhere(
    (destination) =>
        path == destination.path || path.startsWith('${destination.path}/'),
  );
  if (current != -1 &&
      _holdsReminderNavigation(
        _topRoute(shell.branches[current].navigatorKey),
      )) {
    return false;
  }

  final train = ShellDestinations.all.indexOf(ShellDestinations.train);
  final branch = shell.branches[train].navigatorKey;
  final here = branch.currentContext;
  if (here != null && _holdsReminderNavigation(_topRoute(branch))) {
    // Resume a workout or draft left on Train. Resetting this branch would
    // dispose the page and could lose what he had entered there.
    StatefulNavigationShell.of(here).goBranch(train);
    return false;
  }

  router.go(ShellDestinations.trainPath);
  return true;
}

bool _holdsReminderNavigation(Route<dynamic>? top) {
  if (top == null) return false;
  final name = top.settings.name;
  return top is PopupRoute<dynamic> ||
      top.popDisposition == RoutePopDisposition.doNotPop ||
      _entryPaths.contains(name) ||
      name == _writePath ||
      WorkoutPage.hasWorkToKeep(top);
}

/// The two pages of a journal entry, under the Journal page.
const Set<String> _entryPaths = <String>{'new', 'entry/:entryId'};

String _workoutLocation(GoRouterState state) => ShellDestinations.workoutPath(
  state.pathParameters['day']!,
  sessionId: state.uri.queryParameters['session'],
);

/// The page of a new journal entry about a finished workout, under it.
const String _writePath = 'write';

/// Opens Train from the Workout box on Today: Train's first page, unless he
/// left an entry about a workout open there. That page stands in the way of
/// nothing and holds words of his that are kept nowhere else, so he comes
/// back to it instead, as a tap on the Train tab brings him.
void _openTrain(BuildContext context) {
  final shell = StatefulNavigationShell.of(context);
  final train = ShellDestinations.all.indexOf(ShellDestinations.train);
  final top = _topRoute(shell.route.branches[train].navigatorKey);
  if (top?.settings.name == _writePath) {
    shell.goBranch(train);
  } else {
    context.go(ShellDestinations.trainPath);
  }
}

/// The Journal page at [location], with its two entry pages under it:
/// `new` and `entry/:entryId`. [path] is this route's own path segment.
/// Back on the Journal page goes to [backTo]; with none, the page has no
/// Back, because it is a tab's first page.
GoRoute _journalRoute({
  required String path,
  required String location,
  required String? backTo,
}) {
  return GoRoute(
    path: path,
    builder: (BuildContext context, GoRouterState state) {
      return JournalPage(
        onBack: backTo == null ? null : () => context.go(backTo),
        onNewEntry: () => context.go('$location/new'),
        onOpenEntry: (String entryId) =>
            context.go('$location/entry/${Uri.encodeComponent(entryId)}'),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: 'new',
        builder: (BuildContext context, GoRouterState state) {
          return JournalEntryPage(onDone: () => context.go(location));
        },
      ),
      GoRoute(
        path: 'entry/:entryId',
        builder: (BuildContext context, GoRouterState state) {
          return JournalEntryPage(
            // A new page for each entry, so one entry's text is never left
            // in another's box.
            key: ValueKey<String>('entry-${state.pathParameters['entryId']}'),
            entryId: state.pathParameters['entryId'],
            onDone: () => context.go(location),
          );
        },
      ),
    ],
  );
}
