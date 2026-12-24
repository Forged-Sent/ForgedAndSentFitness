import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/local_date.dart';
import '../design/fs_shell.dart';
import '../features/devotional/presentation/devotional_page.dart';
import '../features/journal/presentation/journal_entry_page.dart';
import '../features/journal/presentation/journal_page.dart';
import '../features/session/presentation/email_pages.dart';
import '../features/session/presentation/sign_in_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/terms/presentation/terms_page.dart';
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
///
/// If no file could be opened at the start ([storageFailed]), the app
/// opens on the status page and runs on a store that keeps nothing
/// (FNS-002). While someone is signed in then ([signedIn]), the status
/// page is all the app shows him, on a route of its own outside the tabs:
/// every other location leads to it. His own file is not open, so nothing
/// of his can be shown, and he enters nothing on the store that keeps
/// nothing, which would be there for whoever holds the phone after he
/// signs out. Only the terms page comes before it. Signed out, the tabs
/// are there as FNS-002 has them.
///
/// Before all of it stands the first-launch terms page (FNS-005, S4a-Q1):
/// while [termsAgreed] says the phone holds no agreement to the current
/// version of the terms, every location leads to it, and it leads nowhere
/// else. [refresh] tells the router when that changes.
GoRouter buildFsRouter({
  required String mode,
  required String? startupError,
  required bool storageFailed,
  required bool Function() termsAgreed,
  required bool Function() signInAssented,
  required bool Function() signedIn,
  required Listenable refresh,
}) {
  final destinations = <FsShellDestination>[
    for (final destination in ShellDestinations.all)
      FsShellDestination(label: destination.label, icon: destination.icon),
  ];
  final home = startupError == null && !storageFailed
      ? ShellDestinations.todayPath
      : ShellDestinations.statusPath;

  return GoRouter(
    initialLocation: home,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      final onTerms = state.matchedLocation == ShellDestinations.termsPath;
      if (!termsAgreed()) return onTerms ? null : ShellDestinations.termsPath;
      if (onTerms) return home;
      final onNoStorage =
          state.matchedLocation == ShellDestinations.noStoragePath;
      if (storageFailed && signedIn()) {
        return onNoStorage ? null : ShellDestinations.noStoragePath;
      }
      if (onNoStorage) return home;
      // The email screens are a way in, behind the 18+ terms box of the
      // sign-in screen: without it ticked, they lead back there.
      final location = state.matchedLocation;
      final email =
          location == ShellDestinations.emailSignInPath ||
          location == ShellDestinations.createAccountPath;
      if (email && !signInAssented()) return ShellDestinations.signInPath;
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: ShellDestinations.termsPath,
        builder: (BuildContext context, GoRouterState state) {
          return TermsPage(onAgreed: () => context.go(home));
        },
      ),
      GoRoute(
        path: ShellDestinations.noStoragePath,
        builder: (BuildContext context, GoRouterState state) {
          return FoundationHomeScreen(
            mode: mode,
            startupError: startupError,
            storageFailed: true,
          );
        },
      ),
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
                    onOpenTrain: () => context.go(ShellDestinations.trainPath),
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
                        onSignIn: () =>
                            context.go(ShellDestinations.signInPath),
                      );
                    },
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'sign-in',
                        builder: (BuildContext context, GoRouterState state) {
                          return SignInPage(
                            onBack: () =>
                                context.go(ShellDestinations.settingsPath),
                            onSignedIn: () =>
                                context.go(ShellDestinations.todayPath),
                            onEmail: () =>
                                context.go(ShellDestinations.emailSignInPath),
                          );
                        },
                        routes: <RouteBase>[
                          GoRoute(
                            path: 'email',
                            builder:
                                (BuildContext context, GoRouterState state) {
                                  return EmailSignInPage(
                                    onBack: () => context.go(
                                      ShellDestinations.signInPath,
                                    ),
                                    onSignedIn: () =>
                                        context.go(ShellDestinations.todayPath),
                                    onCreateAccount: () => context.go(
                                      ShellDestinations.createAccountPath,
                                    ),
                                  );
                                },
                            routes: <RouteBase>[
                              GoRoute(
                                path: 'create',
                                builder:
                                    (
                                      BuildContext context,
                                      GoRouterState state,
                                    ) {
                                      return CreateAccountPage(
                                        onBack: () => context.go(
                                          ShellDestinations.emailSignInPath,
                                        ),
                                        onSignedIn: () => context.go(
                                          ShellDestinations.todayPath,
                                        ),
                                      );
                                    },
                              ),
                            ],
                          ),
                        ],
                      ),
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
                        onOpenWorkout: (LocalDate day) =>
                            context.go(ShellDestinations.workoutPath(day.iso)),
                        onFinishWorkout: (FinishNowRequest request) =>
                            context.go(
                              ShellDestinations.workoutPath(request.day.iso),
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
                          return WorkoutPage(
                            // One page per day: its state never carries over
                            // to another day's workout.
                            key: ValueKey<String>('workout-${day.iso}'),
                            day: day,
                            onBack: () =>
                                context.go(ShellDestinations.trainPath),
                            // "Finish now" on Train's card, and only that.
                            finishNow: switch (state.extra) {
                              final FinishNowRequest request => request,
                              _ => null,
                            },
                          );
                        },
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
/// a `PopScope` there says so, as the journal's entry page does while a save
/// or a delete is on its way. Returning the tab to its first page would
/// close that page as surely as Back, so the tab tap waits as Back does. If
/// it did not, a save that then failed would find no page to keep his words
/// or to tell him.
bool _topPageHoldsHim(GlobalKey<NavigatorState> tab) {
  Route<dynamic>? top;
  // Reads the top page and removes nothing: the test is true at once.
  tab.currentState?.popUntil((Route<dynamic> route) {
    top = route;
    return true;
  });
  return top?.popDisposition == RoutePopDisposition.doNotPop;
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
