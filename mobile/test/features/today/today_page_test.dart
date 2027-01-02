import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/data/personal_habits_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/personal_habit.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

const List<String> _inactive = <String>[
  't_motto',
  't_comms',
  't_water',
  't_cal',
  't_steps',
];

FsBoxRow _row(WidgetTester tester, String id) =>
    tester.widget<FsBoxRow>(box(id));

FsProgressRing _ring(WidgetTester tester) =>
    tester.widget<FsProgressRing>(find.byType(FsProgressRing));

class _HeldTodayRepository extends TestDayRepository {
  final ready = Completer<void>();
  bool fail = false;

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) async* {
    if (!ready.isCompleted) await ready.future;
    if (fail) throw StateError('Synthetic Today read failure');
    yield* super.watchDay(ownerId, day);
  }
}

class _HeldNextDay extends TestDayRepository {
  final ready = Completer<void>();
  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) async* {
    if (day == const LocalDate(2026, 11, 11)) await ready.future;
    yield* super.watchDay(ownerId, day);
  }
}

void main() {
  setUpAll(loadAppFonts);

  final reading = loadBundledLibrary().forDate(const LocalDate(2026, 11, 10))!;

  for (final sameOwner in [false, true]) {
    testWidgets('Today clears retained data and controls on store replacement '
        '(same owner: $sameOwner)', (tester) async {
      final first = await pumpApp(tester);
      await completeDevotional(tester);
      await first.store.settings.setShowPreviewPoints(true);
      await tester.pumpAndSettle();
      await scrollTodayToTop(tester);
      expect(_ring(tester).done, 1);
      expect(find.text('STREAK: 1 DAY'), findsOneWidget);
      final devotional = _row(tester, 't_devo');
      expect(devotional.checked, isTrue);
      expect(devotional.points, '+2 pts');
      final oldDevotional = devotional.onTap!;
      final oldWorkout = _row(tester, 't_workout').onTap!;

      final held = _HeldTodayRepository()..fail = sameOwner;
      final fixture = testStore(days: held);
      final replacement = LocalStore(
        ownerId: sameOwner ? first.ownerId : 'replacement-owner',
        days: fixture.days,
        journal: fixture.journal,
        settings: fixture.settings,
        workouts: fixture.workouts,
        close: fixture.close,
      );
      await tester.runAsync(
        () => replacement.workouts.ensurePlan(
          replacement.ownerId,
          () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 14)),
        ),
      );
      try {
        await pumpApp(tester, store: replacement);
        expect(find.text('Loading today…'), findsOneWidget);
        expect(find.text('STREAK: 1 DAY'), findsNothing);
        expect(find.byType(FsProgressRing), findsNothing);
        expect(find.byType(FsBoxRow), findsNothing);
        oldWorkout();
        oldDevotional();
        await tester.pumpAndSettle();
        expect(find.byType(TodayPage), findsOneWidget);
        expect(find.byType(DevotionalPage), findsNothing);
        expect(find.byType(TrainPage), findsNothing);

        held.ready.complete();
        await tester.pumpAndSettle();
        if (sameOwner) {
          expect(find.text('Today could not be loaded.'), findsOneWidget);
          expect(find.byType(FsBoxRow), findsNothing);
          held.fail = false;
          await tapVisible(tester, find.text('TRY AGAIN'));
        }

        expect(_ring(tester).done, 0);
        expect(_row(tester, 't_devo').checked, isFalse);
        expect(_row(tester, 't_devo').points, isNull);
        expect(_row(tester, 't_workout').onTap, isNull);
        oldWorkout();
        oldDevotional();
        await tester.pumpAndSettle();
        expect(find.byType(TodayPage), findsOneWidget);
        expect(find.byType(DevotionalPage), findsNothing);
        expect(find.byType(TrainPage), findsNothing);

        await tapVisible(tester, box('t_devo'));
        expect(find.byType(DevotionalPage), findsOneWidget);
      } finally {
        if (!held.ready.isCompleted) held.ready.complete();
      }
    });
  }

  testWidgets('retained First Orders cannot act on the replacement store', (
    tester,
  ) async {
    final old = await pumpApp(
      tester,
      store: testStore(settings: MemorySettingsRepository()),
    );
    final step = find.byKey(const ValueKey('fs-first-order-devotional'));
    final close = find.byKey(const ValueKey('fs-first-orders-close'));
    final oldStep = tester.widget<FsBoxRow>(step).onTap!;
    final oldClose = tester.widget<FsButton>(close).onPressed!;

    final replacement = await pumpApp(
      tester,
      store: testStore(settings: MemorySettingsRepository()),
    );
    expect(replacement.ownerId, old.ownerId);
    oldClose();
    await tester.pumpAndSettle();
    expect(
      await tester.runAsync(
        () => replacement.store.settings.watchFirstOrdersGone().first,
      ),
      isFalse,
    );
    expect(close, findsOneWidget);
    oldStep();
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsNothing);
    await tapVisible(tester, step);
    expect(find.byType(DevotionalPage), findsOneWidget);
  });

  testWidgets('a day error cannot cross a store replacement', (tester) async {
    await pumpApp(tester, store: testStore(days: _UnreadableDays()));
    final error = find.text('Today could not be loaded.');
    final retry = find.ancestor(
      of: find.text('TRY AGAIN'),
      matching: find.byType(FsButton),
    );
    expect(error, findsOneWidget);
    final oldRetry = tester.widget<FsButton>(retry).onPressed!;
    final held = _HeldTodayRepository()..fail = true;
    try {
      await pumpApp(tester, store: testStore(days: held));
      expect(find.text('Loading today…'), findsOneWidget);
      expect(error, findsNothing);
      expect(retry, findsNothing);
      oldRetry();
      await tester.pumpAndSettle();
      expect(find.text('Loading today…'), findsOneWidget);

      held.ready.complete();
      await tester.pumpAndSettle();
      expect(error, findsOneWidget);
      final retryFromB = tester.widget<FsButton>(retry).onPressed!;
      held.fail = false;
      await tapVisible(tester, retry);
      expect(_ring(tester).done, 0);
      expect(error, findsNothing);

      held.fail = true;
      retryFromB();
      await tester.pumpAndSettle();
      expect(error, findsNothing);
      expect(_ring(tester).done, 0);
    } finally {
      if (!held.ready.isCompleted) held.ready.complete();
    }
  });

  testWidgets('the mission line breaks where the prototype breaks it', (
    tester,
  ) async {
    // The day and the size of the reference pictures. v254's picture
    // (`docs/design/reference/s1-today/v254-today-dark.png`) shows this
    // line balanced over two lines, broken after "forward."
    await pumpApp(tester, clock: TestClock(DateTime(2026, 11, 12, 7, 30)));

    const line =
        'Confess it, drop it, move forward. '
        'Grace covers the man who gets back up.';
    expect(linesOf(tester, find.text(line.toUpperCase())), <String>[
      'CONFESS IT, DROP IT, MOVE FORWARD.',
      'GRACE COVERS THE MAN WHO GETS BACK UP.',
    ]);
    // A screen reader still hears one sentence, as written.
    expect(
      tester.widget<Text>(find.text(line.toUpperCase())).semanticsLabel,
      line,
    );
  });

  testWidgets(
    'Today shows the date, the mission line, the ring and the boxes',
    (tester) async {
      await pumpApp(tester);

      expect(find.text('TUESDAY, NOVEMBER 10'), findsOneWidget);
      expect(find.text('TODAY’S MISSION'), findsOneWidget);
      // November 10 is day 314 of the year; 314 mod 14 is line 6.
      expect(
        find.text('WALK IN STEP WITH THE SPIRIT, THEN GET YOUR REPS IN.'),
        findsOneWidget,
      );
      expect(find.text('START TODAY. GRACE FOR YESTERDAY.'), findsOneWidget);

      expect(_ring(tester).done, 0);
      expect(_ring(tester).total, 7);
      expect(find.text('0/7'), findsOneWidget);
      for (final (label, value) in <(String, String)>[
        ('SPIRIT', '0 OF 2'),
        ('BODY', '0 OF 4'),
        ('BROTHERHOOD', '0 OF 1'),
        ('STREAK', '0 DAYS'),
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
        expect(find.text(value), findsOneWidget, reason: label);
      }

      expect(find.text('Today’s boxes'), findsOneWidget);
      expect(find.byType(FsBoxRow), findsNWidgets(7));
      final devotional = _row(tester, 't_devo');
      expect(devotional.title, 'Daily Devotional');
      expect(devotional.command, 'Stand firm');
      expect(
        devotional.subtitle,
        '${reading.reference}. Tap to open today’s reading',
      );
      expect(devotional.checked, isFalse);
      expect(devotional.onTap, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the other boxes are there and visibly not yet active (P05 acceptance 5)',
    (tester) async {
      final handle = tester.ensureSemantics();
      final app = await pumpApp(tester);
      final days = app.store.days as TestDayRepository;

      for (final id in _inactive) {
        await showBox(tester, id);
        final row = _row(tester, id);
        expect(row.onTap, isNull, reason: id);
        expect(row.checked, isFalse, reason: id);
        expect(row.subtitle, 'Not active yet', reason: id);
        expect(row.showChevron, isFalse, reason: id);
        // Drawn faded: half the opacity of the devotional's row.
        expect(
          tester
              .widget<Opacity>(
                find.descendant(of: box(id), matching: find.byType(Opacity)),
              )
              .opacity,
          0.5,
          reason: id,
        );
        // A screen reader hears it as unavailable and is offered no tap.
        expect(
          tester.getSemantics(box(id)),
          isSemantics(
            label: '${row.title}. Not active yet',
            hasEnabledState: true,
            isEnabled: false,
            hasTapAction: false,
          ),
          reason: id,
        );

        await tester.tap(box(id), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(TodayPage), findsOneWidget, reason: id);
        expect(find.byType(DevotionalPage), findsNothing, reason: id);
      }

      // The devotional's row, by contrast, is a button that can be tapped.
      await showBox(tester, 't_devo');
      expect(
        tester.getSemantics(box('t_devo')),
        isSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasCheckedState: true,
          isChecked: false,
        ),
      );
      expect(
        tester
            .widget<Opacity>(
              find.descendant(
                of: box('t_devo'),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        1,
      );
      expect(days.saveAttempts, 0);
      handle.dispose();
    },
  );

  testWidgets('point values are hidden unless the preview switch is on (Q5)', (
    tester,
  ) async {
    await pumpApp(tester);

    for (final id in <String>['t_devo', ..._inactive]) {
      expect(_row(tester, id).points, isNull, reason: id);
    }
    expect(find.textContaining('PTS'), findsNothing);
    expect(find.textContaining('PREVIEW'), findsNothing);
    // No total is shown anywhere: the app scores nothing.
    expect(find.textContaining('WEEK PTS'), findsNothing);
  });

  testWidgets('a checked devotional shows in the ring, the tally and the row', (
    tester,
  ) async {
    final app = await pumpApp(tester);

    await completeDevotional(tester);
    expect(find.byType(TodayPage), findsOneWidget);
    await scrollTodayToTop(tester);

    expect(_ring(tester).done, 1);
    expect(find.text('1/7'), findsOneWidget);
    expect(find.text('1 OF 2'), findsOneWidget);
    expect(find.text('0 OF 4'), findsOneWidget);
    expect(find.text('STREAK: 1 DAY'), findsOneWidget);
    expect(find.text('1 DAY'), findsOneWidget);
    final row = _row(tester, 't_devo');
    expect(row.checked, isTrue);
    expect(row.subtitle, 'Read today');

    final events = await app.store.days.eventsFor(
      app.ownerId,
      const LocalDate(2026, 11, 10),
      DayItems.devotional,
    );
    expect(events.map((e) => e.id), <String>[eid('e1')]);
    expect(events.single.done, isTrue);
    expect(events.single.ownerId, 'local-test');
  });

  group('past local midnight Today is a new day (P05 acceptance 3)', () {
    testWidgets(
      'new day waits for its program before showing ring and controls',
      (tester) async {
        final days = _HeldNextDay();
        final habits = MemoryPersonalHabitsRepository();
        await habits.saveName(
          HabitSlot.first,
          expectedId: null,
          newId: 'one',
          name: 'Read',
        );
        await habits.setChecked(
          HabitSlot.first,
          'one',
          const LocalDate(2026, 11, 10),
          checked: true,
        );
        final base = testStore(days: days);
        final store = LocalStore(
          ownerId: base.ownerId,
          days: base.days,
          journal: base.journal,
          settings: base.settings,
          workouts: base.workouts,
          personalHabits: habits,
          close: base.close,
        );
        final app = await pumpApp(tester, store: store);
        await completeDevotional(tester);
        await scrollTodayToTop(tester);
        expect(_ring(tester).done, 2);
        final oldTap = _row(tester, 't_devo').onTap!;
        app.clock.time = DateTime(2026, 11, 11, 0, 0, 5);
        await tester.pump(const Duration(hours: 16, minutes: 31));
        await tester.pump();
        expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
        expect(find.text('Loading today…'), findsOneWidget);
        expect(find.byType(FsProgressRing), findsNothing);
        expect(find.byType(FsBoxRow), findsNothing);
        oldTap();
        await tester.pump();
        expect(find.byType(DevotionalPage), findsNothing);
        days.ready.complete();
        await tester.pumpAndSettle();
        expect(_ring(tester).done, 0);
        expect(_ring(tester).total, 8);
        expect(_row(tester, 't_devo').checked, isFalse);
        oldTap();
        await tester.pump();
        expect(find.byType(DevotionalPage), findsNothing);
      },
    );

    testWidgets('with the app left open', (tester) async {
      final app = await pumpApp(tester);
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      expect(_row(tester, 't_devo').checked, isTrue);

      // Midnight passes with Today on screen and nobody touching it.
      app.clock.time = DateTime(2026, 11, 11, 0, 0, 5);
      await tester.pump(const Duration(hours: 16, minutes: 31));
      await tester.pumpAndSettle();

      expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
      expect(find.text('TUESDAY, NOVEMBER 10'), findsNothing);
      expect(_row(tester, 't_devo').checked, isFalse);
      expect(_ring(tester).done, 0);
      expect(find.text('0/7'), findsOneWidget);
      // Yesterday counts toward the streak, and today not being done yet
      // does not break it.
      expect(find.text('STREAK: 1 DAY'), findsOneWidget);
      expect(find.text('1 DAY'), findsOneWidget);
      // The new day has its own mission line.
      expect(
        find.text('WALK IN STEP WITH THE SPIRIT, THEN GET YOUR REPS IN.'),
        findsNothing,
      );

      // Checking the new day makes it two.
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      expect(find.text('STREAK: 2 DAYS'), findsOneWidget);
      expect(
        (await app.savedDoneDays(tester)).keys,
        unorderedEquals(const <LocalDate>[
          LocalDate(2026, 11, 10),
          LocalDate(2026, 11, 11),
        ]),
      );
    });

    testWidgets('when the app is resumed after midnight', (tester) async {
      final app = await pumpApp(tester);
      await completeDevotional(tester);
      await scrollTodayToTop(tester);

      // The phone is put away at night and picked up the next morning. No
      // timer runs while the app is in the background.
      app.clock.time = DateTime(2026, 11, 11, 6, 15);
      await backgroundAndResume(tester);

      expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
      expect(_row(tester, 't_devo').checked, isFalse);
      expect(_ring(tester).done, 0);
      expect(find.text('STREAK: 1 DAY'), findsOneWidget);
    });

    /// The date in the header, also where he has scrolled past it.
    String headerDate(WidgetTester tester) => tester
        .widget<FsHeroHeader>(find.byType(FsHeroHeader, skipOffstage: false))
        .kicker!;
    final tuesday = heroDateLine(const LocalDate(2026, 11, 10));
    final wednesday = heroDateLine(const LocalDate(2026, 11, 11));

    /// Draws frame after frame until the page has [date], and in each of
    /// them the devotional is checked only under Tuesday's.
    Future<void> turnTo(WidgetTester tester, String date) async {
      for (var i = 0; i < 20; i++) {
        await tester.pump();
        final shown = headerDate(tester);
        if (box('t_devo').evaluate().isNotEmpty) {
          expect(_row(tester, 't_devo').checked, shown == tuesday);
        } else {
          expect(shown, wednesday);
        }
        if (shown == date) return;
      }
      fail('The page never had $date.');
    }

    /// Midnight passes, and the new day is not read yet.
    Future<void> passMidnight(WidgetTester tester, _SlowNewDay days) async {
      days.clock.time = DateTime(2026, 11, 11, 0, 0, 5);
      await tester.pump(const Duration(hours: 16, minutes: 31));
    }

    testWidgets(
      'while the new day is read loading hides yesterday; then the new day appears',
      (tester) async {
        final days = _SlowNewDay();
        await pumpApp(
          tester,
          store: testStore(days: days),
          clock: days.clock,
        );
        await completeDevotional(tester);
        await scrollTodayToTop(tester);

        void yesterdayWhole() {
          expect(find.text('TUESDAY, NOVEMBER 10'), findsOneWidget);
          expect(find.text('WEDNESDAY, NOVEMBER 11'), findsNothing);
          expect(_row(tester, 't_devo').checked, isTrue);
          expect(_ring(tester).done, 1);
        }

        yesterdayWhole();
        final oldTap = _row(tester, 't_devo').onTap!;
        await passMidnight(tester, days);
        await tester.pump();
        expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
        expect(find.text('Loading today…'), findsOneWidget);
        expect(find.byType(FsProgressRing), findsNothing);
        expect(box('t_devo'), findsNothing);
        oldTap();
        await tester.pump();
        expect(find.byType(DevotionalPage), findsNothing);
        days.answer();
        await tester.pumpAndSettle();
        expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
        expect(find.text('TUESDAY, NOVEMBER 10'), findsNothing);
        expect(_row(tester, 't_devo').checked, isFalse);
        expect(_ring(tester).done, 0);
      },
    );

    testWidgets('the new day cannot be read: the page has its date, nothing '
        'of yesterday, and "Try again" reads it', (tester) async {
      final days = _SlowNewDay();
      await pumpApp(
        tester,
        store: testStore(days: days),
        clock: days.clock,
      );
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      await passMidnight(tester, days);
      days.fail();

      void nothingOfYesterday() {
        expect(find.text('TUESDAY, NOVEMBER 10'), findsNothing);
        expect(find.byType(FsProgressRing), findsNothing);
        expect(find.text('STREAK: 1 DAY'), findsNothing);
        expect(box('t_devo'), findsNothing);
      }

      await turnTo(tester, wednesday);
      nothingOfYesterday();
      expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      nothingOfYesterday();

      expect(days.reads, hasLength(1));
      await tester.tap(find.text('TRY AGAIN'));
      await tester.pump();
      nothingOfYesterday();
      await tester.pump(const Duration(seconds: 1));
      nothingOfYesterday();
      expect(days.reads, hasLength(2));
      days.answer();
      await tester.pumpAndSettle();
      expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
      expect(_row(tester, 't_devo').checked, isFalse);
    });

    testWidgets('midnight leaves him where he was: the place on the page, '
        'the box the keyboard is on, and a tap that is on its way', (
      tester,
    ) async {
      final days = _SlowNewDay();
      await pumpApp(
        tester,
        store: testStore(days: days),
        clock: days.clock,
      );
      await completeDevotional(tester);
      final row = box('t_devo');
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(todayScrollable).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      final place = position.pixels;
      expect(place, greaterThan(0));
      final focus = Focus.of(
        tester.element(
          find.descendant(of: row, matching: find.byType(Text)).first,
        ),
      )..requestFocus();
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      final finger = await tester.startGesture(tester.getCenter(row));

      await passMidnight(tester, days);
      await tester.pump();
      expect(headerDate(tester), wednesday);
      expect(box('t_devo'), findsNothing);
      days.answer();
      await tester.pumpAndSettle();
      expect(_row(tester, 't_devo').checked, isFalse);
      expect(position.pixels, place);
      expect(focus.hasPrimaryFocus, isTrue);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.byType(DevotionalPage), findsNothing);
      await tapVisible(tester, row);
      expect(find.byType(DevotionalPage), findsOneWidget);
    });

    testWidgets('a day missed in between ends the streak', (tester) async {
      final app = await pumpApp(tester);
      await completeDevotional(tester);
      await scrollTodayToTop(tester);

      app.clock.time = DateTime(2026, 11, 12, 6, 15);
      await backgroundAndResume(tester);

      expect(find.text('THURSDAY, NOVEMBER 12'), findsOneWidget);
      expect(find.text('START TODAY. GRACE FOR YESTERDAY.'), findsOneWidget);
      expect(find.text('0 DAYS'), findsOneWidget);
    });
  });

  group('on a day with no workout the Workout box is not a to-do', () {
    // The default plan from Monday, November 9: lifting on Monday,
    // Wednesday and Friday, the optional fourth day (Saturday) off, rest
    // on Sunday.
    Future<AppHarness> pumpOn(WidgetTester tester, DateTime time) async {
      final store = testStore();
      await tester.runAsync(
        () => store.workouts.ensurePlan(
          store.ownerId,
          () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
        ),
      );
      return pumpApp(tester, store: store, clock: TestClock(time));
    }

    for (final (name, time) in <(String, DateTime)>[
      ('the optional day that is off', DateTime(2026, 11, 14, 9)),
      ('the weekly rest day', DateTime(2026, 11, 15, 9)),
    ]) {
      testWidgets('$name: it reads "Rest day", cannot be tapped and is '
          'not counted', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpOn(tester, time);

        // Seven boxes are listed and six are counted: the ring, the tally
        // and the Body line.
        expect(_ring(tester).done, 0);
        expect(_ring(tester).total, 6);
        expect(find.text('0/6'), findsOneWidget);
        expect(find.text('0 OF 3'), findsOneWidget);
        expect(find.text('0 OF 4'), findsNothing);
        expect(find.byType(FsBoxRow), findsNWidgets(7));

        await showBox(tester, 't_workout');
        final row = _row(tester, 't_workout');
        expect(row.title, 'Workout');
        expect(row.subtitle, 'Rest day');
        expect(row.checked, isFalse);
        expect(row.onTap, isNull);
        expect(row.showChevron, isFalse);
        expect(
          tester.getSemantics(box('t_workout')),
          isSemantics(
            label: 'Workout. Rest day',
            hasEnabledState: true,
            isEnabled: false,
            hasTapAction: false,
          ),
        );

        await tester.tap(box('t_workout'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(TodayPage), findsOneWidget);
        expect(find.byType(TrainPage), findsNothing);
        handle.dispose();
      });
    }

    // The maintainer, 2026-11-21: the days before the plan starts and after
    // it ends follow the same rule, in the words Train has for the day.
    for (final (name, planMadeOn, words) in <(String, LocalDate, String)>[
      // A plan made on Saturday, November 14 starts on Monday the 16th.
      (
        'a day before the plan starts',
        const LocalDate(2026, 11, 14),
        'Plan starts Monday',
      ),
      // A plan from November 2025: its 365 days ended on November 9, 2026.
      (
        'a day after the plan has ended',
        const LocalDate(2025, 11, 10),
        'Plan complete',
      ),
    ]) {
      testWidgets('$name: it reads "$words", cannot be tapped and is not '
          'counted', (tester) async {
        final handle = tester.ensureSemantics();
        final store = testStore();
        await tester.runAsync(
          () => store.workouts.ensurePlan(
            store.ownerId,
            () => WorkoutPlan.startingFor(planMadeOn),
          ),
        );
        await pumpApp(
          tester,
          store: store,
          clock: TestClock(DateTime(2026, 11, 14, 9)),
        );

        expect(_ring(tester).total, 6);
        expect(find.text('0/6'), findsOneWidget);
        expect(find.text('0 OF 3'), findsOneWidget);

        await showBox(tester, 't_workout');
        final row = _row(tester, 't_workout');
        expect(row.subtitle, words);
        expect(row.checked, isFalse);
        expect(row.onTap, isNull);
        expect(row.points, isNull);
        expect(
          tester.getSemantics(box('t_workout')),
          isSemantics(
            label: 'Workout. $words',
            hasEnabledState: true,
            isEnabled: false,
            hasTapAction: false,
          ),
        );

        // Train says the same for the day.
        await scrollTodayToTop(tester);
        await openTab(tester, 'Train');
        expect(find.text(words), findsWidgets);
        handle.dispose();
      });
    }

    testWidgets('with the devotional done, the day counts one of six', (
      tester,
    ) async {
      await pumpOn(tester, DateTime(2026, 11, 14, 9));

      await completeDevotional(tester);
      await scrollTodayToTop(tester);

      expect(_ring(tester).done, 1);
      expect(_ring(tester).total, 6);
      expect(find.text('1/6'), findsOneWidget);
    });

    testWidgets('no point value stands beside it', (tester) async {
      final app = await pumpOn(tester, DateTime(2026, 11, 14, 9));
      await tester.runAsync(
        () => app.store.settings.setShowPreviewPoints(true),
      );
      await tester.pumpAndSettle();

      await showBox(tester, 't_workout');
      expect(_row(tester, 't_workout').points, isNull);
      expect(_row(tester, 't_devo').points, '+2 pts');
    });

    testWidgets('on a lifting day of the same plan it is the box it was', (
      tester,
    ) async {
      await pumpOn(tester, DateTime(2026, 11, 13, 9));

      expect(_ring(tester).total, 7);
      expect(find.text('0 OF 4'), findsOneWidget);
      await showBox(tester, 't_workout');
      final row = _row(tester, 't_workout');
      expect(row.subtitle, 'Checks itself when you finish a workout');
      expect(row.onTap, isNotNull);
    });

    testWidgets('a member with no plan yet has no rest day', (tester) async {
      // He has not opened Train, so nothing says which days he rests.
      await pumpApp(tester, clock: TestClock(DateTime(2026, 11, 14, 9)));

      expect(_ring(tester).total, 7);
      await showBox(tester, 't_workout');
      expect(
        _row(tester, 't_workout').subtitle,
        'Checks itself when you finish a workout',
      );
    });

    testWidgets('a Workout box that is checked stays checked and counted', (
      tester,
    ) async {
      // Not reachable through the screens today: a workout is filed under
      // the day it was started on, and one started on a rest day does not
      // check the box (record 2026-12-05-rest-day-activity).
      final app = await pumpOn(tester, DateTime(2026, 11, 14, 9));
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: eid('rest-day'),
            ownerId: app.ownerId,
            item: DayItems.workout,
            tappedAt: DateTime(2026, 11, 14, 8),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_ring(tester).done, 1);
      expect(_ring(tester).total, 7);
      await showBox(tester, 't_workout');
      final row = _row(tester, 't_workout');
      expect(row.checked, isTrue);
      expect(row.subtitle, 'Finished in Train');
    });
  });

  testWidgets('where nothing is kept, Today says so', (tester) async {
    await pumpApp(tester, store: testStore(days: _ForgetfulDays()));

    expect(find.text(notSavedNotice), findsOneWidget);
  });

  testWidgets('on a phone, where the day is saved, it does not', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text(notSavedNotice), findsNothing);
  });

  testWidgets('a day that cannot be loaded says so and can be tried again', (
    tester,
  ) async {
    final days = _UnreadableDays();
    await pumpApp(tester, store: testStore(days: days));

    expect(find.text('Today could not be loaded.'), findsOneWidget);
    expect(find.byType(FsBoxRow), findsNothing);
    // The header still shows the date; only the day's data is missing.
    expect(find.text('TUESDAY, NOVEMBER 10'), findsOneWidget);

    days.unreadable = false;
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();

    expect(find.text('Today could not be loaded.'), findsNothing);
    expect(find.byType(FsBoxRow), findsNWidgets(7));
  });

  for (final scale in <double>[1.3, 2.0]) {
    testWidgets('nothing overflows at $scale times the text size', (
      tester,
    ) async {
      await pumpApp(tester, textScale: scale);
      expect(tester.takeException(), isNull);
      for (final id in <String>['t_devo', ..._inactive]) {
        await showBox(tester, id);
        expect(tester.takeException(), isNull, reason: id);
      }
    });
  }

  testWidgets('nor on a small phone at 1.3 times the text size', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(320, 568), textScale: 1.3);
    expect(tester.takeException(), isNull);
    for (final id in <String>['t_devo', ..._inactive]) {
      await showBox(tester, id);
      expect(tester.takeException(), isNull, reason: id);
    }
  });
}

/// A store that keeps nothing, as the web preview's does.
class _ForgetfulDays extends TestDayRepository {
  @override
  bool get durable => false;
}

/// A store that cannot be read until the test says otherwise.
class _UnreadableDays extends TestDayRepository {
  bool unreadable = true;

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) => unreadable
      ? Stream<DayRecord>.error(StateError('The test refused this read.'))
      : super.watchDay(ownerId, day);
}

/// November 11 is read only when the test says so. Each time it is asked
/// for is a read of its own.
class _SlowNewDay extends TestDayRepository {
  final TestClock clock = TestClock();
  final List<StreamController<DayRecord>> reads =
      <StreamController<DayRecord>>[];

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) {
    if (day != const LocalDate(2026, 11, 11)) {
      return super.watchDay(ownerId, day);
    }
    reads.add(StreamController<DayRecord>());
    return reads.last.stream;
  }

  void answer() => reads.last.add(
    const DayRecord(ownerId: 'local-test', day: LocalDate(2026, 11, 11)),
  );

  /// This read has failed and is over: only another one can answer.
  void fail() => reads.last
    ..addError(StateError('The test refused this.'))
    ..close();
}
