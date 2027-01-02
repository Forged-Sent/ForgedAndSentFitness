import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:go_router/go_router.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_view_model.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show newSession;

WorkoutSession _workout(
  String id,
  String title,
  DateTime start, {
  bool finished = true,
}) {
  final made = newSession(id, start, owner: 'local-test');
  final finish = finished ? start.add(const Duration(minutes: 30)) : null;
  return WorkoutSession(
    id: id,
    ownerId: 'local-test',
    day: LocalDate.of(start),
    program: made.program,
    planDay: made.planDay,
    planWeek: made.planWeek,
    title: title,
    sessionType: made.sessionType,
    minutes: made.minutes,
    startedAtUtc: start.toUtc(),
    startUtcOffset: start.timeZoneOffset,
    finishedAtUtc: finish?.toUtc(),
    finishUtcOffset: finish?.timeZoneOffset,
    finishEventId: eid('$id-finish'),
    exercises: made.exercises,
  );
}

List<WorkoutSession> _history() => <WorkoutSession>[
  _workout('a', 'Synthetic Ridge Press', DateTime(2025, 3, 4, 6)),
  _workout('b', 'Synthetic Ridge Press', DateTime(2025, 3, 4, 17)),
  _workout('c', 'Synthetic RIDGE Carry', DateTime(2026, 11, 2, 7)),
  _workout('d', 'Synthetic Harbor Pull', DateTime(2026, 11, 3, 7)),
];

Future<LocalStore> _store(
  WidgetTester tester,
  List<WorkoutSession> workouts,
) async {
  final store = testStore();
  await tester.runAsync(() async {
    await store.workouts.ensurePlan(
      'local-test',
      () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
    );
    for (final workout in workouts) {
      await store.workouts.storeOtherWorkout(workout);
    }
  });
  return store;
}

Future<AppHarness> _launch(
  WidgetTester tester,
  LocalStore store, {
  Size size = phone,
  double textScale = 1,
}) async {
  final app = await pumpApp(
    tester,
    store: store,
    clock: TestClock(DateTime(2026, 11, 25, 19)),
    size: size,
    textScale: textScale,
  );
  await openTab(tester, 'Train');
  return app;
}

final Finder _find = find.byKey(const ValueKey<String>('fs-history-find'));
final Finder _clear = find.byKey(
  const ValueKey<String>('fs-history-find-clear'),
);

Finder _result(String id) => find.byKey(ValueKey<String>('fs-find-result-$id'));

Finder _listed(String id) =>
    find.byKey(ValueKey<String>('fs-earlier-workout-$id'));

VoidCallback _tapOf(WidgetTester tester, String id) =>
    tester.widget<FsChevronRow>(_result(id)).onTap!;

Future<void> _search(WidgetTester tester, String text) async {
  if (find.byType(TextField).evaluate().isEmpty) {
    await tapVisible(tester, _find);
  }
  await typeInto(tester, find.byType(TextField), text);
}

Future<void> _expectNothingOpens(
  WidgetTester tester,
  VoidCallback stale,
) async {
  stale();
  await tester.pumpAndSettle();
  expect(find.byType(WorkoutPage), findsNothing);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets(
    'Search reveals matches and Tab can open the first without a tap',
    (tester) async {
      await _launch(tester, await _store(tester, _history()));
      await _search(tester, 'ridGe');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final count = find.byKey(
        const ValueKey<String>('fs-history-find-status'),
      );
      expect(count.hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(count)).hasPrimaryFocus, isTrue);
      expect(find.byType(WorkoutPage), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
        'c',
      );
    },
  );

  testWidgets('finds by part of a title, newest date first, keeps the whole '
      'listing and opens the chosen duplicate by its id', (tester) async {
    await _launch(tester, await _store(tester, _history()));
    await _search(tester, '  rIdGe ');

    expect(_result('a'), findsOneWidget);
    expect(_result('b'), findsOneWidget);
    expect(_result('c'), findsOneWidget);
    expect(_result('d'), findsNothing);
    final c = tester.getTopLeft(_result('c')).dy;
    final a = tester.getTopLeft(_result('a')).dy;
    final b = tester.getTopLeft(_result('b')).dy;
    expect(c, lessThan(a));
    expect(a, lessThan(b));
    final first = tester.widget<FsChevronRow>(_result('a'));
    final second = tester.widget<FsChevronRow>(_result('b'));
    expect(first.subtitle, contains('March 4, 2025'));
    expect(first.subtitle, contains('Finished'));
    expect(first.subtitle, isNot(second.subtitle));
    for (final id in <String>['a', 'b', 'c', 'd']) {
      expect(_listed(id), findsOneWidget);
    }
    expect(
      tester.getTopLeft(_listed('a')).dy,
      lessThan(tester.getTopLeft(_listed('d')).dy),
    );

    await tapVisible(tester, _result('b'));
    expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId, 'b');
    expect(lockedSummary, findsOneWidget);
    await openTab(tester, 'Train');
    await openTab(tester, 'Train');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('no match, Clear, Cancel and a restart keep no search', (
    tester,
  ) async {
    final app = await _launch(tester, await _store(tester, _history()));
    await _search(tester, 'no such synthetic title');
    expect(find.textContaining('No earlier workout title'), findsOneWidget);
    expect(_result('a'), findsNothing);
    expect(_listed('a'), findsOneWidget);

    await tapVisible(tester, _clear);
    expect(find.text('Type part of a workout title.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );

    await _search(tester, 'harbor');
    await tapVisible(tester, _find);
    expect(find.byType(TextField), findsNothing);
    expect(_result('d'), findsNothing);
    await tapVisible(tester, _find);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );

    await _search(tester, 'harbor');
    await relaunchApp(tester, app);
    await openTab(tester, 'Train');
    expect(find.byType(TextField), findsNothing);
    expect(_listed('d'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one earlier workout offers no finder', (tester) async {
    await _launch(
      tester,
      await _store(tester, <WorkoutSession>[_history().first]),
    );
    expect(_listed('a'), findsOneWidget);
    expect(_find, findsNothing);
  });

  testWidgets('old choices open nothing after the query, Cancel, another '
      'tab, a covering dialog or changed rows', (tester) async {
    final store = await _store(tester, _history());
    await _launch(tester, store);

    await _search(tester, 'ridge');
    var stale = _tapOf(tester, 'a');
    await _search(tester, 'ridge press');
    await _expectNothingOpens(tester, stale);

    stale = _tapOf(tester, 'a');
    await tapVisible(tester, _find);
    await _expectNothingOpens(tester, stale);

    await _search(tester, 'ridge');
    stale = _tapOf(tester, 'a');
    await openTab(tester, 'Today');
    await _expectNothingOpens(tester, stale);
    await openTab(tester, 'Train');
    expect(find.byType(TextField), findsNothing);

    await _search(tester, 'ridge');
    stale = _tapOf(tester, 'a');
    final page = tester.element(find.byType(TrainPage));
    unawaited(
      showDialog<void>(
        context: page,
        useRootNavigator: true,
        builder: (_) => const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();
    await _expectNothingOpens(tester, stale);
    Navigator.of(page, rootNavigator: true).pop();
    await tester.pumpAndSettle();

    stale = _tapOf(tester, 'a');
    await tester.runAsync(
      () => store.workouts.storeOtherWorkout(
        _workout('e', 'Synthetic Ridge Row', DateTime(2025, 5, 5, 6)),
      ),
    );
    await tester.pumpAndSettle();
    expect(_result('e'), findsOneWidget);
    await _expectNothingOpens(tester, stale);
  });

  testWidgets(
    'a choice from old rows is inert when the model updates before the frame',
    (tester) async {
      final store = await _store(tester, _history());
      await _launch(tester, store);
      await _search(tester, 'ridge');
      final stale = _tapOf(tester, 'a');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      var calledBeforeFrame = false;
      final subscription = container.listen(trainViewModelProvider, (_, next) {
        if (calledBeforeFrame ||
            !(next.value?.earlier
                    .expand((day) => day.sessions)
                    .any((session) => session.id == 'e') ??
                false))
          return;
        expect(_result('e'), findsNothing);
        calledBeforeFrame = true;
        stale();
      });
      addTearDown(subscription.close);
      await tester.runAsync(
        () => store.workouts.storeOtherWorkout(
          _workout('e', 'Synthetic Ridge Row', DateTime(2025, 5, 5, 6)),
        ),
      );
      await tester.pumpAndSettle();
      expect(calledBeforeFrame, isTrue);
      expect(find.byType(WorkoutPage), findsNothing);
      expect(_result('e'), findsOneWidget);
      await tapVisible(tester, _result('a'));
      expect(
        tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
        'a',
      );
    },
  );

  for (final opening in [true, false]) {
    testWidgets(
      'finder ${opening ? 'opener' : 'choice'} is inert before the tab switch frame',
      (tester) async {
        await _launch(tester, await _store(tester, _history()));
        late VoidCallback stale;
        if (opening) {
          stale = tester.widget<FsButton>(_find).onPressed!;
        } else {
          await _search(tester, 'ridge');
          stale = _tapOf(tester, 'a');
        }
        tester
            .widget<StatefulNavigationShell>(
              find.byType(StatefulNavigationShell),
            )
            .goBranch(ShellDestinations.all.indexOf(ShellDestinations.today));
        stale();
        if (opening) {
          tester
              .widget<StatefulNavigationShell>(
                find.byType(StatefulNavigationShell),
              )
              .goBranch(ShellDestinations.all.indexOf(ShellDestinations.train));
        }
        await tester.pumpAndSettle();
        expect(find.byType(WorkoutPage), findsNothing);
        if (!opening) await openTab(tester, 'Train');
        expect(find.byType(TextField), findsNothing);
        expect(tester.takeException(), isNull);
        await _search(tester, 'harbor');
        await tapVisible(tester, _result('d'));
        expect(
          tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
          'd',
        );
      },
    );
  }

  testWidgets('leaving and returning before a frame retires the finder', (
    tester,
  ) async {
    await _launch(tester, await _store(tester, _history()));
    await _search(tester, 'ridge');
    final stale = _tapOf(tester, 'a');
    final shell = tester.widget<StatefulNavigationShell>(
      find.byType(StatefulNavigationShell),
    );
    shell.goBranch(ShellDestinations.all.indexOf(ShellDestinations.today));
    shell.goBranch(ShellDestinations.all.indexOf(ShellDestinations.train));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await _expectNothingOpens(tester, stale);
    await _search(tester, 'harbor');
    expect(_result('d'), findsOneWidget);
  });

  testWidgets('a root cover blocks a retained result and preserves its query', (
    tester,
  ) async {
    await _launch(tester, await _store(tester, _history()));
    await _search(tester, 'ridge');
    final result = _tapOf(tester, 'a');
    final page = tester.element(find.byType(TrainPage));
    unawaited(
      showDialog<void>(
        context: page,
        useRootNavigator: true,
        builder: (_) => const AlertDialog(content: Text('Cover stays')),
      ),
    );
    result();
    await tester.pumpAndSettle();
    expect(find.text('Cover stays'), findsOneWidget);
    expect(find.byType(WorkoutPage), findsNothing);
    Navigator.of(page, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'ridge',
    );
    await tapVisible(tester, _result('a'));
    expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId, 'a');
  });

  testWidgets('a choice opens once', (tester) async {
    await _launch(tester, await _store(tester, _history()));
    await _search(tester, 'harbor');
    final pick = _tapOf(tester, 'd');
    pick();
    pick();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsOneWidget);
    await openTab(tester, 'Train');
    await openTab(tester, 'Train');
    await _expectNothingOpens(tester, pick);
  });

  testWidgets('another store retires the query and the old choices', (
    tester,
  ) async {
    final first = await _store(tester, _history());
    final second = await _store(tester, _history());
    await _launch(tester, first);
    await _search(tester, 'harbor');
    final stale = _tapOf(tester, 'd');
    await _launch(tester, second);
    expect(find.byType(TextField), findsNothing);
    expect(_result('d'), findsNothing);
    await _expectNothingOpens(tester, stale);
  });

  testWidgets('the workout being discarded cannot be chosen', (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      _history().first,
      _workout(
        'open',
        'Synthetic Open Session',
        DateTime(2026, 11, 16, 7),
        finished: false,
      ),
    ]);
    await _launch(tester, store);
    final workouts = store.workouts as TestWorkoutRepository;
    workouts.hold();
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-train-discard')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-discard-confirm')),
    );
    await _search(tester, 'open session');
    expect(tester.widget<FsChevronRow>(_result('open')).onTap, isNull);
    workouts.release();
    await tester.pumpAndSettle();
  });

  testWidgets('at 320 wide, 3.12 text and a keyboard, the field has focus '
      'and a result can be reached', (tester) async {
    await _launch(
      tester,
      await _store(tester, _history()),
      size: const Size(320, 568),
      textScale: 3.12,
    );
    // At maximum scaling Earlier days begins below this week's rows.
    await tester.scrollUntilVisible(
      _find,
      220,
      scrollable: find
          .descendant(
            of: find.byType(TrainPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tapVisible(tester, _find);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 216);
    await tester.pumpAndSettle();
    await typeInto(tester, find.byType(TextField), 'harbor');
    await tester.ensureVisible(_result('d'));
    await tester.pumpAndSettle();
    expect(tester.getSize(_result('d')).height, greaterThanOrEqualTo(48));
    // This row is taller than the unobscured viewport, so tap its visible
    // title instead of its centre, which is behind the keyboard.
    final top = tester.getTopLeft(_result('d'));
    expect(top.dy, greaterThanOrEqualTo(0));
    expect(top.dy + 28, lessThan(568 - 216));
    await tester.tapAt(top + const Offset(46, 28));
    await tester.pumpAndSettle();
    expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId, 'd');
    expect(tester.takeException(), isNull);
  });
}
