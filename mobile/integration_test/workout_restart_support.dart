import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart' as app;
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_number_field.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

/// Shared by the two halves of the workout restart test (P07 acceptance 5:
/// start, two sets, kill, relaunch, finish, on the Android emulator).
///
/// A test cannot outlive the app it runs in, so the test is two files, run
/// one after the other with the app's process stopped in between. Each
/// starts the real app: `startApp()`, the real SQLite file in the app's own
/// folder.
///
///     flutter test integration_test/workout_restart_1_start_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_restart_2_finish_test.dart -d <device>
///
/// `--no-uninstall` on the first keeps the app and its data on the device;
/// the test runner stops the app's process when the run ends, with the
/// workout in progress. The second installs over it, starts a new process,
/// and checks what that process finds. It uninstalls the app afterwards.
///
/// The app is new on the device when the first half starts: the half
/// uninstalls nothing itself, so run it on an emulator without the app, or
/// after the second half of an earlier run.
///
/// **The clock.** A workout can be started only on a day that has one, and
/// logging weights needs a lifting day. The test must pass whatever day it
/// is run on, so both halves start the app on the phone's clock moved
/// forward by whole days to the next lifting day: Monday, Wednesday or
/// Friday. Nothing else about the clock changes: it still runs, so the
/// time between the two halves is real time. Both halves must run on the
/// same real day, or they would not agree on the day they moved to.
/// A release build refuses to start on any clock but the phone's
/// (`clockForStart` in `main.dart`); these tests run in debug mode.
class NextLiftingDayClock implements Clock {
  NextLiftingDayClock() : _shift = Duration(days: _daysToLiftingDay());

  final Duration _shift;

  static const Set<int> _liftingDays = <int>{
    DateTime.monday,
    DateTime.wednesday,
    DateTime.friday,
  };

  static int _daysToLiftingDay() {
    final today = LocalDate.of(DateTime.now());
    for (var days = 0; days < 7; days++) {
      if (_liftingDays.contains(today.addDays(days).weekday)) return days;
    }
    throw StateError('No lifting day in the next week.');
  }

  @override
  DateTime now() {
    final real = DateTime.now();
    // Calendar days, not 24-hour steps: the hour on the clock stays the
    // same across a daylight-saving change.
    return DateTime(
      real.year,
      real.month,
      real.day + _shift.inDays,
      real.hour,
      real.minute,
      real.second,
      real.millisecond,
    );
  }
}

final Finder trainTab = find.byKey(const ValueKey<String>('fs-tab-train'));
final Finder todayTab = find.byKey(const ValueKey<String>('fs-tab-today'));
final Finder trainTodayRow = find.byKey(
  const ValueKey<String>('fs-train-today'),
);
final Finder startWorkoutButton = find.byKey(
  const ValueKey<String>('fs-start-workout'),
);
final Finder finishWorkoutButton = find.byKey(
  const ValueKey<String>('fs-finish-workout'),
);
final Finder prayerAmenButton = find.byKey(
  const ValueKey<String>('fs-prayer-amen'),
);
final Finder workoutClock = find.byKey(
  const ValueKey<String>('fs-workout-clock'),
);
final Finder lockedSummary = find.byKey(
  const ValueKey<String>('fs-workout-locked'),
);
final Finder workoutBox = find.byKey(
  const ValueKey<String>('fs-box-t_workout'),
);

/// A number box by where it stands on the page, not by its key, which is
/// the set's own: the box keeps it when its exercise moves.
Finder _numberBox(String place) => find.byWidgetPredicate(
  (Widget widget) => widget is FsNumberField && widget.place == place,
  description: 'the number box at $place',
);

Finder repsField(int exercise, int set) => _numberBox('fs-reps-$exercise-$set');
Finder weightField(int exercise, int set) =>
    _numberBox('fs-weight-$exercise-$set');

/// The two exercises of a superset, drawn as one group.
final Finder supersetGroup = find.byKey(
  const ValueKey<String>('fs-superset-group'),
);

/// The superset of each workout a new member's plan can open on (plan day
/// 1 on a Monday, day 3 on a Wednesday, day 5 on a Friday), by the
/// workout's title: the names a full gym gives its two movements, first
/// and second. On each of the three days they are the sixth and seventh
/// exercises, places 5 and 6. Written out here and not read from the app,
/// so a test that uses it fails if the app loses or moves the mark.
const Map<String, (String a1, String a2)>
supersetPairByTitle = <String, (String, String)>{
  // Plan day 1.
  'Full Body A: Back Squat': ('Cable Curl', 'Cable Overhead Triceps Extension'),
  // Plan day 3.
  'Full Body B: Deadlift': ('Incline Dumbbell Curl', 'Cable Triceps Kickback'),
  // Plan day 5.
  'Full Body C: Bench Press': (
    'Preacher Curl Machine',
    'Cable Triceps Pushdown',
  ),
};

/// Checks that [session] holds the mark of its day's superset at places 5
/// and 6, that those two exercises are the expected ones by name, and
/// that the page draws exactly them as one group.
Future<void> expectSupersetOf(
  WidgetTester tester,
  WorkoutSession session,
) async {
  final pair = supersetPairByTitle[session.title];
  expect(
    pair,
    isNotNull,
    reason:
        '"${session.title}" is not one of the three workouts a new plan '
        'opens on. Start with the app not installed.',
  );
  final (first, second) = pair!;
  expect(session.superset, <int>[5, 6]);
  expect(session.exercises[5].name, first);
  expect(session.exercises[6].name, second);
  expect(session.supersetLabels, <String?>[
    null,
    null,
    null,
    null,
    null,
    'A1',
    'A2',
  ]);

  await showOnWorkoutPage(tester, supersetGroup);
  expect(supersetGroup, findsOneWidget);
  Finder inGroup(Finder what) =>
      find.descendant(of: supersetGroup, matching: what);
  expect(inGroup(find.text(first)), findsOneWidget);
  expect(inGroup(find.text(second)), findsOneWidget);
  // The exercise before the pair is outside the group.
  expect(inGroup(find.text(session.exercises[4].name)), findsNothing);
}

/// "Add set", under the rows of one exercise.
Finder addSetButton(int exercise) =>
    find.byKey(ValueKey<String>('fs-add-set-$exercise'));

/// "Remove", under a row he added while it is empty.
Finder removeSetButton(int exercise, int set) =>
    find.byKey(ValueKey<String>('fs-remove-set-$exercise-$set'));

Finder scrollableOf(Type page) =>
    find.descendant(of: find.byType(page), matching: find.byType(Scrollable));

/// What the two sets hold after the first half.
const List<(String reps, String weight)> enteredSets = <(String, String)>[
  ('5', '135'),
  ('4', '137.5'),
];

/// What the set he adds holds, in the device test for adding a set.
const (String reps, String weight) addedSet = ('6', '100');

/// Starts the app as the launcher does, on the next lifting day, and waits
/// for Today's boxes.
Future<NextLiftingDayClock> startAppOnLiftingDay(WidgetTester tester) async {
  final clock = NextLiftingDayClock();
  await app.startApp(testClock: clock);
  await tester.pumpAndSettle();
  for (var i = 0; i < 100 && find.byType(FsBoxRow).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(TodayPage), findsOneWidget);
  return clock;
}

/// Pumps until [finder] finds something, for up to ten seconds.
///
/// On a device a save is real work on another thread: the screen changes
/// a moment after the tap, and `pumpAndSettle` does not wait for it.
Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  expect(finder, findsWidgets);
}

/// Pumps until [finder] finds nothing, for up to ten seconds.
Future<void> pumpUntilGone(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  expect(finder, findsNothing);
}

/// Opens the Train tab and waits for today's row.
///
/// At larger text sizes the row can start below the foot of the screen,
/// where the page has not built it: after two seconds without it, Train is
/// scrolled until the row is built, and the row is brought into view. At
/// the default size Train is never scrolled: the test waits for the row as
/// it always has.
Future<void> openTrain(WidgetTester tester) async {
  await tester.tap(trainTab);
  await tester.pumpAndSettle();
  for (var i = 0; i < 100 && trainTodayRow.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    final train = scrollableOf(TrainPage);
    if (largerText(tester) &&
        i >= 20 &&
        trainTodayRow.evaluate().isEmpty &&
        train.evaluate().isNotEmpty) {
      await tester.drag(train.first, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
  }
  expect(find.byType(TrainPage), findsOneWidget);
  expect(trainTodayRow, findsOneWidget);
  await bringIntoView(tester, trainTodayRow);
}

/// Whether the phone's text is larger than its default size. Only then
/// does a device test bring a row or a button into view, or look further
/// for it: at the default size every test does just what it did before.
bool largerText(WidgetTester tester) =>
    tester.platformDispatcher.textScaleFactor > 1.0;

/// At larger text sizes, where [finder]'s one widget reaches above the top
/// or below the foot of its list's window, scrolls the list just until the
/// widget is whole in the window: first its top to the window's top
/// (`keepVisibleAtStart`), then its foot to the window's foot
/// (`keepVisibleAtEnd`). A widget taller than the window keeps its top at
/// the window's top. The list stays put where the widget is whole in the
/// window already. At the default size it does nothing at all.
Future<void> bringIntoView(WidgetTester tester, Finder finder) async {
  if (!largerText(tester)) return;
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
  );
  await tester.pump();
  // The first step can only have brought it nearer; if the list rebuilt
  // without it, the test's own next step says so.
  if (finder.evaluate().isNotEmpty) {
    final element = tester.element(finder);
    final window = Scrollable.maybeOf(element)?.context.size?.height;
    if (window == null || tester.getSize(finder).height <= window) {
      await Scrollable.ensureVisible(
        element,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  }
  await tester.pumpAndSettle();
}

/// At larger text sizes only, brings [finder] onto the screen on [page]'s
/// list before a test reads or taps it.
///
/// At a larger text size a page can be taller than the screen, and its
/// list builds only what is on the screen, so a row or a button the test
/// needs may not be built at all. The list is dragged 200 points at a
/// time, or half its window where that is less, toward its end, or first toward its top with [fromTop], until
/// [finder] is on the screen, for at most [steps] drags; where the list
/// reaches an end first, the drags turn back. The widget is then brought
/// whole into view, unless [bring] is false. The list is waited for
/// first, since a page still loading its data has none. If the list never
/// comes or the drags run out, the test fails here, naming [what]. At the
/// default size it does nothing at all.
Future<void> reachAtLargerText(
  WidgetTester tester,
  Finder finder, {
  required Type page,
  required String what,
  bool fromTop = false,
  bool bring = true,
  int steps = 40,
}) async {
  if (!largerText(tester)) return;
  final list = scrollableOf(page);
  for (var i = 0; i < 100 && list.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(
    list,
    findsWidgets,
    reason:
        'At a larger text size, looking for $what: the page has no list '
        'after ten seconds.',
  );
  var up = fromTop;
  for (var i = 0; i < steps && finder.evaluate().isEmpty; i++) {
    final position = tester.state<ScrollableState>(list.first).position;
    if (up && position.pixels <= position.minScrollExtent + 0.5) {
      up = false;
    } else if (!up && position.pixels >= position.maxScrollExtent - 0.5) {
      up = true;
    }
    // At most half the list's window, so no row is passed over unseen.
    final step = math.min(200.0, position.viewportDimension / 2);
    await tester.drag(list.first, Offset(0, up ? step : -step));
    await tester.pumpAndSettle();
  }
  expect(
    finder,
    findsWidgets,
    reason:
        'At a larger text size, $what was not on the screen after $steps '
        'drags of the list.',
  );
  if (bring) await bringIntoView(tester, finder.first);
}

/// Opens today's workout page from Train.
Future<void> openTodaysWorkout(WidgetTester tester) async {
  await openTrain(tester);
  await tester.tap(trainTodayRow);
  await tester.pumpAndSettle();
  for (var i = 0; i < 100 && find.byType(WorkoutPage).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(WorkoutPage), findsOneWidget);
  await reachStartAtLargerText(tester);
}

/// Checks that [finder] finds nothing on [page]'s list, [what] naming it.
///
/// At the default size that is `expect(finder, findsNothing)` where the
/// list stands, as the device tests have always checked it. At larger text
/// sizes the list can be taller than the screen, and builds only what is on
/// the screen, so a test that has moved the list could miss what is left
/// elsewhere on it: there the list is taken to its top and moved down by
/// half its window at a time to its end, [finder] must find nothing at each
/// step, and the list is then put back where it stood.
Future<void> expectNowhereOnList(
  WidgetTester tester,
  Finder finder, {
  required Type page,
  required String what,
}) async {
  if (!largerText(tester)) {
    expect(finder, findsNothing);
    return;
  }
  final position = tester
      .state<ScrollableState>(scrollableOf(page).first)
      .position;
  final stood = position.pixels;
  position.jumpTo(position.minScrollExtent);
  await tester.pumpAndSettle();
  for (var i = 0; ; i++) {
    expect(
      finder,
      findsNothing,
      reason:
          'At a larger text size, $what was found on the list, '
          '${position.pixels.round()} points down.',
    );
    if (position.pixels >= position.maxScrollExtent - 0.5) break;
    expect(i, lessThan(400), reason: 'The list of $page has no end.');
    position.jumpTo(
      math.min(
        position.pixels + position.viewportDimension / 2,
        position.maxScrollExtent,
      ),
    );
    await tester.pumpAndSettle();
  }
  position.jumpTo(stood);
  await tester.pumpAndSettle();
}

/// [expectNowhereOnList] on the workout page's list.
Future<void> expectNowhereOnWorkoutPage(
  WidgetTester tester,
  Finder finder, {
  required String what,
}) => expectNowhereOnList(tester, finder, page: WorkoutPage, what: what);

/// [reachAtLargerText] on the workout page's list.
Future<void> reachOnWorkoutPage(
  WidgetTester tester,
  Finder finder, {
  required String what,
  bool fromTop = false,
}) => reachAtLargerText(
  tester,
  finder,
  page: WorkoutPage,
  what: what,
  fromTop: fromTop,
);

/// At larger text sizes the workout page's top can be taller than the
/// screen, so the list has not built the start button below it. Only then,
/// the page's list is waited for and dragged until the button is built,
/// or what stands in its place once the day is started or finished (the
/// clock, the locked summary), for at most 30 drags; the start button is
/// then brought into view. Which of the three the page shows is for the
/// test to check, as at the default size: a test that needs the button and
/// finds the clock fails at its own next step. If none of the three is
/// built after the drags, the test fails here. At the default size it does
/// nothing at all.
Future<void> reachStartAtLargerText(WidgetTester tester) async {
  if (!largerText(tester)) return;
  await reachAtLargerText(
    tester,
    find.byWidgetPredicate(
      (Widget widget) => _startClockOrSummary.contains(widget.key),
    ),
    page: WorkoutPage,
    what: 'the start button, the clock or the locked summary',
    bring: false,
    steps: 30,
  );
  if (startWorkoutButton.evaluate().isNotEmpty) {
    await bringIntoView(tester, startWorkoutButton);
  }
}

/// The keys of [startWorkoutButton], [workoutClock] and [lockedSummary].
final Set<Key> _startClockOrSummary = <Key>{
  const ValueKey<String>('fs-start-workout'),
  const ValueKey<String>('fs-workout-clock'),
  const ValueKey<String>('fs-workout-locked'),
};

String trainTodaySubtitle(WidgetTester tester) =>
    tester.widget<FsChevronRow>(trainTodayRow).subtitle;

/// Brings a widget of the workout page onto the screen with a finger.
Future<void> showOnWorkoutPage(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: scrollableOf(WorkoutPage).first,
  );
  await tester.pumpAndSettle();
}

/// Types into one number box, as the keyboard does.
Future<void> typeNumber(WidgetTester tester, Finder field, String text) async {
  await showOnWorkoutPage(tester, field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// What a number box shows.
String shownIn(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .controller
    .text;

/// The session the app's own store holds for the day the clock shows,
/// read from the real database file.
Future<WorkoutSession?> storedSession(WidgetTester tester, Clock clock) async {
  final store = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  ).read(localStoreProvider);
  return store.workouts
      .watchSession(store.ownerId, LocalDate.of(clock.now()))
      .first;
}

/// Whether the day's Workout box is checked in the real database file.
Future<bool> workoutBoxStored(WidgetTester tester, LocalDate day) async {
  final store = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  ).read(localStoreProvider);
  final record = await store.days.watchDay(store.ownerId, day).first;
  return record.isDone('workout');
}

/// "12:34" or "1:02:03" as seconds.
int clockSeconds(String text) => text
    .split(':')
    .map(int.parse)
    .fold<int>(0, (total, part) => total * 60 + part);
