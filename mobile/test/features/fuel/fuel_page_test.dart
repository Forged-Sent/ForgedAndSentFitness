import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/design/fs_section_head.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/fuel/domain/fuel_day.dart';
import 'package:forged_and_sent/src/features/fuel/presentation/fuel_page.dart';
import 'package:forged_and_sent/src/features/fuel/presentation/fuel_view_model.dart';
import 'package:forged_and_sent/src/features/fuel/presentation/water_goal_card.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/data/day_repository.dart';
import 'package:forged_and_sent/src/features/today/data/today_content.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';

import '../../support/fs_test_support.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

final Finder _more = _key('fs-water-more');
final Finder _less = _key('fs-water-less');
final Finder _fast = _key('fs-fasting-today');
final Finder _problem = _key('fs-fuel-problem');
final Finder _saveGoal = _key('fs-water-goal-save');

/// The number box whose screen reader name is [label].
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  ),
  matching: find.byType(TextField),
);

const LocalDate _today = LocalDate(2026, 11, 10);

/// How many boxes Today's ring says are done.
int ringCount(WidgetTester tester) => tester
    .widget<FsProgressRing>(find.byType(FsProgressRing, skipOffstage: false))
    .done;

void main() {
  setUpAll(loadAppFonts);

  TestFuelRepository fuelOf(AppHarness app) =>
      app.store.fuel as TestFuelRepository;

  Future<void> setGoal(WidgetTester tester, String goal) async {
    await openSettings(tester);
    await typeInto(tester, _field('Daily water goal in ounces'), goal);
    await tapVisible(tester, _saveGoal);
    await systemBack(tester);
  }

  testWidgets('water adds up with the buttons and a typed amount, and is '
      'there after the app is closed', (tester) async {
    final app = await pumpApp(tester);
    await openTab(tester, 'Fuel');
    expect(find.text('0 oz'), findsOneWidget);
    expect(find.text('Goal met'), findsNothing);
    expect(find.byType(FsMeter), findsNothing);

    await tapVisible(tester, _more);
    await tapVisible(tester, _more);
    expect(find.text('16 oz'), findsOneWidget);
    await tapVisible(tester, _less);
    expect(find.text('8 oz'), findsOneWidget);
    await typeInto(tester, _field('Ounces to add'), '20');
    await tapVisible(tester, _key('fs-water-add-amount'));
    expect(find.text('28 oz'), findsOneWidget);
    // The box is empty again, so a second tap cannot add it twice.
    expect(
      tester.widget<TextField>(_field('Ounces to add')).controller!.text,
      isEmpty,
    );

    await relaunchApp(tester, app);
    await openTab(tester, 'Fuel');
    expect(find.text('28 oz'), findsOneWidget);
  });

  testWidgets('without a goal the bar only counts, Hydrate is not checked, '
      'and Fuel leads to Settings', (tester) async {
    final app = await pumpApp(tester);
    await fuelOf(app).changeWater(app.store.ownerId, _today, 400);
    await tester.pumpAndSettle();
    await showBox(tester, 't_water');
    final row = tester.widget<FsBoxRow>(box('t_water'));
    expect(row.checked, isFalse);
    expect(row.subtitle, 'Log your water in Fuel');
    // A tap leads to Fuel and checks nothing.
    await tester.tap(box('t_water'));
    await tester.pumpAndSettle();
    expect(find.byType(FuelPage), findsOneWidget);
    expect(find.text('400 oz'), findsOneWidget);
    await tapVisible(tester, _key('fs-water-set-goal'));
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('No daily goal set.'), findsOneWidget);
  });

  testWidgets('Hydrate checks itself when his water reaches his goal, is '
      'unchecked when he takes it back, and records no completion', (
    tester,
  ) async {
    final app = await pumpApp(tester);
    await setGoal(tester, '16');
    FsBoxRow hydrate() => tester.widget<FsBoxRow>(box('t_water'));
    await showBox(tester, 't_water');
    expect(hydrate().checked, isFalse);
    expect(hydrate().subtitle, '0 of 16 oz. Log it in Fuel');
    expect(ringCount(tester), 0);

    await openTab(tester, 'Fuel');
    await tapVisible(tester, _more);
    await tapVisible(tester, _more);
    expect(find.text('16 of 16 oz'), findsOneWidget);
    expect(find.text('Goal met'), findsOneWidget);
    await openTab(tester, 'Today');
    await showBox(tester, 't_water');
    expect(hydrate().checked, isTrue);
    expect(hydrate().subtitle, 'Water goal met');
    expect(ringCount(tester), 1);

    await openTab(tester, 'Fuel');
    await tapVisible(tester, _less);
    await openTab(tester, 'Today');
    await showBox(tester, 't_water');
    expect(hydrate().checked, isFalse);
    expect(ringCount(tester), 0);

    // Completions are what a later build sends to his account. Hydrate
    // comes from private totals, so there is none, under any name.
    final DayRepository days = app.store.days;
    final done = await tester.runAsync(
      () => days.watchDoneByDay(app.store.ownerId).first,
    );
    expect(done, isEmpty);
    expect((days as TestDayRepository).saveAttempts, 0);
    for (final item in <String>['hydrate', 'water', 't_water']) {
      expect(await app.savedEvents(tester, _today, item), isEmpty);
    }
  });

  testWidgets('a fast is kept for its day, checks no box and is gone the '
      'next day', (tester) async {
    final clock = TestClock();
    final app = await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _fast);
    expect(tester.widget<Switch>(_fast).value, isTrue);
    await openTab(tester, 'Today');
    for (final id in <String>['t_water', 't_cal']) {
      await showBox(tester, id);
      expect(tester.widget<FsBoxRow>(box(id)).checked, isFalse, reason: id);
    }
    expect(tester.widget<FsBoxRow>(box('t_cal')).subtitle, 'Not active yet');
    expect(ringCount(tester), 0);
    expect((app.store.days as TestDayRepository).saveAttempts, 0);

    await relaunchApp(tester, app);
    await openTab(tester, 'Fuel');
    expect(tester.widget<Switch>(_fast).value, isTrue);
    clock.time = clock.time.add(const Duration(days: 1));
    await backgroundAndResume(tester);
    expect(tester.widget<Switch>(_fast).value, isFalse);
  });

  testWidgets('a tap after midnight on yesterday\'s page changes neither day, '
      'and says so', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _more);
    clock.time = DateTime(2026, 11, 11, 0, 1);
    await tapVisible(tester, _more);
    expect(find.text(fuelNewDayNotice), findsOneWidget);
    expect(find.text('0 oz'), findsOneWidget);
    final fuel = app.store.fuel;
    final owner = app.store.ownerId;
    Future<FuelDay?> saved(LocalDate day) =>
        tester.runAsync(() => fuel.watchDay(owner, day).first);
    expect(await saved(_today), const FuelDay(waterOz: 8));
    expect(await saved(_today.addDays(1)), const FuelDay());
    // The next tap is today's.
    await tapVisible(tester, _more);
    expect(find.text('8 oz'), findsOneWidget);
    expect(_problem, findsNothing);
  });

  testWidgets('while the new day is still being read, neither Today nor Fuel '
      'shows yesterday\'s water', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await pumpApp(tester, clock: clock);
    await setGoal(tester, '8');
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _more);
    expect(find.text('Goal met'), findsOneWidget);
    fuelOf(app).slowFrom = _today.addDays(1);
    clock.time = DateTime(2026, 11, 11, 0, 1);
    // The store never answers, so the app is not waited for.
    await backgroundAndResume(tester);
    expect(find.text('8 of 8 oz'), findsNothing);
    expect(find.text('Loading…'), findsOneWidget);
    await openTab(tester, 'Today');
    // The rest of Today does not wait for Fuel.
    expect(ringCount(tester), 0);
    expect(tester.widget<FsBoxRow>(box('t_devo')).onTap, isNotNull);
    await showBox(tester, 't_water');
    expect(tester.widget<FsBoxRow>(box('t_water')).checked, isFalse);
    expect(tester.widget<FsBoxRow>(box('t_water')).subtitle, 'Loading…');
  });

  testWidgets('water held from yesterday fails after midnight: today is not '
      'told to try again, and is told what became of it', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    fuelOf(app).hold();
    await tester.tap(_more);
    await tester.pump();
    clock.time = DateTime(2026, 11, 11, 0, 1);
    await backgroundAndResume(tester);
    fuelOf(app).failWrites = true;
    fuelOf(app).release();
    await tester.pumpAndSettle();
    fuelOf(app).failWrites = false;
    expect(find.text(fuelNotSavedNotice), findsNothing);
    expect(find.text(fuelLateFailureNotice), findsOneWidget);
    expect(find.text('0 oz'), findsOneWidget);
  });

  testWidgets('water held from yesterday fails after midnight, before the '
      'page has seen the new day: still not "Try again"', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    fuelOf(app).hold();
    await tester.tap(_more);
    await tester.pump();
    // Midnight passes; nothing has told the page yet.
    clock.time = DateTime(2026, 11, 11, 0, 1);
    fuelOf(app).failWrites = true;
    fuelOf(app).release();
    await tester.pumpAndSettle();
    fuelOf(app).failWrites = false;
    expect(find.text(fuelNotSavedNotice), findsNothing);
    expect(find.text(fuelLateFailureNotice), findsOneWidget);
    expect(find.text('0 oz'), findsOneWidget);
  });

  testWidgets('a failure said yesterday does not stand over today', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    fuelOf(app).failWrites = true;
    await tapVisible(tester, _more);
    expect(find.text(fuelNotSavedNotice), findsOneWidget);
    fuelOf(app).failWrites = false;
    clock.time = DateTime(2026, 11, 11, 0, 1);
    await backgroundAndResume(tester);
    expect(_problem, findsNothing);
  });

  for (final (name, slow) in <(String, bool)>[
    ('is slow to be read', true),
    ('cannot be read', false),
  ]) {
    testWidgets('a tap after midnight on a page not yet redrawn: he is told '
        'it is a new day also while the new day $name', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
      final app = await pumpApp(tester, clock: clock);
      await openTab(tester, 'Fuel');
      clock.time = DateTime(2026, 11, 11, 0, 1);
      if (slow) {
        fuelOf(app).slowFrom = const LocalDate(2026, 11, 11);
      } else {
        fuelOf(app).failReads = true;
      }
      await tester.tap(_more);
      await tester.pumpAndSettle();
      expect(find.text('8 oz'), findsNothing);
      expect(find.text(fuelNewDayNotice), findsOneWidget);
    });
  }

  testWidgets('"Add" tapped twice at once adds what he typed once', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Fuel');
    await typeInto(tester, _field('Ounces to add'), '20');
    final add = tester.widget<FsButton>(_key('fs-water-add-amount')).onPressed!;
    add();
    add();
    await tester.pumpAndSettle();
    expect(find.text('20 oz'), findsOneWidget);
    // Nor later, by the button as it was before the page was drawn again.
    add();
    await tester.pumpAndSettle();
    expect(find.text('20 oz'), findsOneWidget);
  });

  testWidgets('"Set a goal in Settings" leaves a journal entry open while it '
      'is being saved, and shows it', (tester) async {
    final journal = TestJournalRepository();
    await pumpApp(tester, store: testStore(journal: journal));
    await tapVisible(tester, heroButton(FsHeroActionKind.journal));
    await typeInto(tester, entryBox, 'Held words');
    await tester.ensureVisible(entrySave);
    await tester.pumpAndSettle();
    final held = journal.gate = Completer<void>();
    await tester.tap(entrySave);
    await tester.pump();
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _key('fs-water-set-goal'));
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(find.byType(SettingsPage), findsNothing);
    journal.failWrites = true;
    held.complete();
    await tester.pumpAndSettle();
    expect(find.text('Held words'), findsOneWidget);
  });

  testWidgets('"Set a goal in Settings" closes no page he left open on '
      'Today: words typed in a journal entry and not saved, with no save on '
      'its way, are still there', (tester) async {
    await pumpApp(tester);
    await tapVisible(tester, heroButton(FsHeroActionKind.journal));
    await typeInto(tester, entryBox, 'Draft words');
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _key('fs-water-set-goal'));
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(find.text('Draft words'), findsOneWidget);
  });

  testWidgets('"Set a goal in Settings" with words typed under today\'s '
      'reading and not saved: the reading is shown as he left it', (
    tester,
  ) async {
    await pumpApp(tester);
    await openDevotional(tester);
    await typeInto(tester, journalBox, 'Words under the reading');
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _key('fs-water-set-goal'));
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.text('Words under the reading'), findsOneWidget);
  });

  testWidgets('"Set a goal in Settings" with Settings already open on Today, '
      'or nothing open there, shows Settings', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _key('fs-water-set-goal'));
    expect(find.byType(SettingsPage), findsOneWidget);
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _key('fs-water-set-goal'));
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(_field('Daily water goal in ounces'), findsOneWidget);
  });

  testWidgets('an amount typed again after midnight, while yesterday\'s is '
      'being saved, stays', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    await typeInto(tester, _field('Ounces to add'), '20');
    fuelOf(app).hold();
    await tester.tap(_key('fs-water-add-amount'));
    await tester.pump();
    clock.time = DateTime(2026, 11, 11, 0, 1);
    await backgroundAndResume(tester);
    await typeInto(tester, _field('Ounces to add'), '20');
    fuelOf(app).release();
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(_field('Ounces to add')).controller!.text,
      '20',
    );
    expect(find.text('0 oz'), findsOneWidget);
  });

  testWidgets('another man\'s file on the same day: nothing he typed, was told '
      'or had is carried over', (tester) async {
    LocalStore storeOf(String owner) {
      final store = testStore();
      return LocalStore(
        ownerId: owner,
        days: store.days,
        fuel: TestFuelRepository(),
        journal: store.journal,
        settings: store.settings,
        workouts: store.workouts,
        close: store.close,
      );
    }

    final first = storeOf('man1');
    final second = storeOf('man2');
    await first.fuel.changeWater('man1', _today, 48);
    await first.fuel.setWaterGoal('man1', 64);
    (first.fuel as TestFuelRepository).failWrites = true;
    var shown = first;
    late StateSetter change;
    final clock = TestClock();
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(shown),
              clockProvider.overrideWithValue(clock),
            ],
            child: MaterialApp(
              theme: FsTheme.dark,
              home: Scaffold(
                body: Column(
                  children: <Widget>[
                    Expanded(
                      child: FuelPage(
                        title: 'Fuel',
                        kicker: '',
                        actions: const <FsHeroAction>[],
                        onSetGoal: () {},
                      ),
                    ),
                    const Expanded(
                      child: SingleChildScrollView(child: WaterGoalCard()),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('48 of 64 oz'), findsOneWidget);
    await tapVisible(tester, _more);
    expect(_problem, findsOneWidget);
    await typeInto(tester, _field('Ounces to add'), '20');
    await typeInto(tester, _field('Daily water goal in ounces'), '90');

    (second.fuel as TestFuelRepository).slowFrom = _today;
    change(() => shown = second);
    await tester.pumpAndSettle();
    // While the second man's is still being read, and after.
    expect(find.textContaining('48'), findsNothing);
    expect(find.text('64 oz a day'), findsNothing);
    (second.fuel as TestFuelRepository).slowFrom = null;
    ProviderScope.containerOf(
      tester.element(find.byType(FuelPage)),
    ).invalidate(fuelDayProvider);
    await tester.pumpAndSettle();
    expect(find.text('0 oz'), findsOneWidget);
    expect(find.text('No daily goal set.'), findsOneWidget);
    expect(_problem, findsNothing);
    for (final label in <String>[
      'Ounces to add',
      'Daily water goal in ounces',
    ]) {
      expect(
        tester.widget<TextField>(_field(label)).controller!.text,
        isEmpty,
        reason: label,
      );
    }
  });

  testWidgets('one man\'s goal is still being saved when another man\'s file '
      'is opened and he types the same number: the first save does not '
      'empty his box', (tester) async {
    LocalStore storeOf(String owner) {
      final store = testStore();
      return LocalStore(
        ownerId: owner,
        days: store.days,
        fuel: TestFuelRepository(),
        journal: store.journal,
        settings: store.settings,
        workouts: store.workouts,
        close: store.close,
      );
    }

    final first = storeOf('man1');
    final second = storeOf('man2');
    var shown = first;
    late StateSetter change;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ProviderScope(
            overrides: [localStoreProvider.overrideWithValue(shown)],
            child: MaterialApp(
              theme: FsTheme.dark,
              home: const Scaffold(
                body: SingleChildScrollView(child: WaterGoalCard()),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    const box = 'Daily water goal in ounces';
    await typeInto(tester, _field(box), '90');
    (first.fuel as TestFuelRepository).hold();
    await tester.tap(_saveGoal);
    await tester.pump();

    change(() => shown = second);
    await tester.pumpAndSettle();
    await typeInto(tester, _field(box), '90');
    (first.fuel as TestFuelRepository).release();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field(box)).controller!.text, '90');
    expect(
      await tester.runAsync(() => second.fuel.watchWaterGoal('man2').first),
      isNull,
    );
  });

  testWidgets('buttons kept from one man\'s page, pressed after another '
      'man\'s file is opened, change nothing of his: water, fast or goal', (
    tester,
  ) async {
    LocalStore storeOf(String owner) {
      final store = testStore();
      return LocalStore(
        ownerId: owner,
        days: store.days,
        fuel: TestFuelRepository(),
        journal: store.journal,
        settings: store.settings,
        workouts: store.workouts,
        close: store.close,
      );
    }

    final first = storeOf('man1');
    final second = storeOf('man2');
    await first.fuel.changeWater('man1', _today, 48);
    await first.fuel.setWaterGoal('man1', 64);
    await second.fuel.setWaterGoal('man2', 100);
    var shown = first;
    late StateSetter change;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(shown),
              clockProvider.overrideWithValue(TestClock()),
            ],
            child: MaterialApp(
              theme: FsTheme.dark,
              home: Scaffold(
                body: Column(
                  children: <Widget>[
                    Expanded(
                      child: FuelPage(
                        title: 'Fuel',
                        kicker: '',
                        actions: const <FsHeroAction>[],
                        onSetGoal: () {},
                      ),
                    ),
                    const Expanded(
                      child: SingleChildScrollView(child: WaterGoalCard()),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    await typeInto(tester, _field('Daily water goal in ounces'), '90');
    final more = tester.widget<FsButton>(_more).onPressed!;
    final fast = (tester.widget(_fast) as dynamic).onChanged as Function;
    final saveGoal = tester.widget<FsButton>(_saveGoal).onPressed!;
    final removeGoal = tester
        .widget<FsButton>(_key('fs-water-goal-clear'))
        .onPressed!;

    change(() => shown = second);
    await tester.pumpAndSettle();
    more();
    await tester.pumpAndSettle();
    fast(true);
    await tester.pumpAndSettle();
    saveGoal();
    await tester.pumpAndSettle();
    removeGoal();
    await tester.pumpAndSettle();

    final (day, goal) = (await tester.runAsync(
      () async => (
        await second.fuel.watchDay('man2', _today).first,
        await second.fuel.watchWaterGoal('man2').first,
      ),
    ))!;
    expect(day.waterOz, 0);
    expect(day.fasting, isFalse);
    expect(goal, 100);
    expect(find.text('0 of 100 oz'), findsOneWidget);
    expect(_problem, findsNothing);
  });

  // FNS-011 proposes that nothing from Fuel leaves the phone. This build
  // sends nothing at all after start-up; what could carry it later is what
  // the app writes down to be sent (completion events), what it hands to the
  // phone (alerts) and what it logs. So the same morning is lived twice,
  // once with a full Fuel day and once with none, and those three must come
  // out the same. The import checks are in fuel_privacy_test.dart.
  testWidgets('a day with water, a goal met and fasting leaves the same '
      'completion events, alerts and log lines as a day with none', (
    tester,
  ) async {
    Future<(List<String>, List<String>, List<String>)> live({
      required bool withFuel,
    }) async {
      final logged = <String>[];
      final printer = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) =>
          logged.add(message ?? '');
      final alerts = FakeRestAlerts();
      final days = _SeenDays();
      try {
        await pumpApp(
          tester,
          store: testStore(days: days),
          restAlerts: alerts,
        );
        if (withFuel) {
          await setGoal(tester, '16');
          await openTab(tester, 'Fuel');
          await tapVisible(tester, _more);
          await tapVisible(tester, _more);
          await tapVisible(tester, _fast);
          expect(find.text('Goal met'), findsOneWidget);
          await openTab(tester, 'Today');
          await showBox(tester, 't_water');
          expect(tester.widget<FsBoxRow>(box('t_water')).checked, isTrue);
          await scrollTodayToTop(tester);
        }
        await completeDevotional(tester);
      } finally {
        debugPrint = printer;
      }
      // Every completion the app tried to save, under any name, with all
      // it holds: nothing of Fuel may ride along in one.
      final events = <String>[
        for (final event in days.seen)
          <Object?>[
            event.id,
            event.ownerId,
            event.day.iso,
            event.item,
            event.done,
            event.tappedAtUtc.toIso8601String(),
            event.utcOffset,
            event.replacesEventId,
          ].join('|'),
      ];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      return (events, <String>[...alerts.calls], logged);
    }

    final without = await live(withFuel: false);
    final withIt = await live(withFuel: true);
    expect(without.$1, hasLength(1), reason: 'the devotional, once');
    expect(withIt.$1, without.$1);
    expect(withIt.$2, without.$2);
    expect(withIt.$3, without.$3);
  });

  testWidgets('another man\'s file on the same day, Today on screen: none of '
      'the first man\'s water, goal or checked boxes stands while the '
      'second man\'s day is still being read', (tester) async {
    // Tall enough that every box of Today is built.
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gate = Completer<void>();
    LocalStore storeOf(String owner, DayRepository days) {
      final store = testStore();
      return LocalStore(
        ownerId: owner,
        days: days,
        fuel: TestFuelRepository(),
        journal: store.journal,
        settings: store.settings,
        workouts: store.workouts,
        close: store.close,
      );
    }

    final first = storeOf('man1', TestDayRepository());
    final second = storeOf('man2', _SlowDays(gate.future));
    await first.fuel.changeWater('man1', _today, 48);
    await first.fuel.setWaterGoal('man1', 48);
    var shown = first;
    late StateSetter change;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(shown),
              clockProvider.overrideWithValue(TestClock()),
              devotionalLibraryProvider.overrideWith(
                (ref) async => loadBundledLibrary(),
              ),
              todayContentProvider.overrideWith(
                (ref) async => loadBundledTodayContent(),
              ),
              workoutLibraryProvider.overrideWith(
                (ref) async => loadBundledWorkoutLibrary(),
              ),
            ],
            child: MaterialApp(
              theme: FsTheme.dark,
              home: Scaffold(
                body: TodayPage(
                  onOpenDevotional: () {},
                  onOpenSettings: () {},
                  onOpenTrain: () {},
                  onOpenFuel: () {},
                  onNewJournalEntry: () {},
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    // The first man's goal is met: Hydrate is checked and the ring counts it.
    FsBoxRow hydrate() => tester.widget<FsBoxRow>(box('t_water'));
    expect(hydrate().checked, isTrue);
    expect(hydrate().subtitle, 'Water goal met');
    expect(ringCount(tester), 1);

    change(() => shown = second);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // The second man's day has not been read yet: no box of the first
    // man's stands, checked or not, and no count of his.
    expect(box('t_water'), findsNothing);
    expect(find.text('Water goal met'), findsNothing);
    expect(find.byType(FsProgressRing, skipOffstage: false), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(hydrate().checked, isFalse);
    expect(find.text('Water goal met'), findsNothing);
    expect(ringCount(tester), 0);
    expect(find.textContaining('in Fuel'), findsOneWidget);
  });

  testWidgets('a goal that fails to save after he left Settings is told when '
      'he is back', (tester) async {
    final app = await pumpApp(tester);
    await openSettings(tester);
    await typeInto(tester, _field('Daily water goal in ounces'), '64');
    fuelOf(app)
      ..hold()
      ..failWrites = true;
    await tester.tap(_saveGoal);
    await tester.pump();
    await systemBack(tester);
    fuelOf(app).release();
    await tester.pumpAndSettle();
    await openSettings(tester);
    expect(_key('fs-water-goal-not-saved'), findsOneWidget);
  });

  testWidgets('a goal typed while the old one is being removed stays, and one '
      'he cannot see cannot be removed', (tester) async {
    final store = testStore();
    final fuel = store.fuel as TestFuelRepository;
    await fuel.setWaterGoal(store.ownerId, 64);
    await pumpApp(tester, store: store);
    await openSettings(tester);
    fuel.hold();
    await tester.ensureVisible(_key('fs-water-goal-clear'));
    await tester.tap(_key('fs-water-goal-clear'));
    await tester.pump();
    await tester.enterText(_field('Daily water goal in ounces'), '90');
    fuel.release();
    await tester.pumpAndSettle();
    // Also when it stood there before he removed the old one.
    await fuel.setWaterGoal(store.ownerId, 64);
    await tester.pumpAndSettle();
    await tapVisible(tester, _key('fs-water-goal-clear'));
    await tester.pumpAndSettle();
    expect(find.text('No daily goal set.'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(_field('Daily water goal in ounces'))
          .controller!
          .text,
      '90',
    );
    await tapVisible(tester, _saveGoal);
    expect(find.text('90 oz a day'), findsOneWidget);
    fuel.failGoalReads = true;
    ProviderScope.containerOf(
      tester.element(find.byType(SettingsPage)),
    ).invalidate(waterGoalProvider);
    await tester.pumpAndSettle();
    expect(
      find.text('Your goal could not be read on this phone.'),
      findsOneWidget,
    );
    final remove = _key('fs-water-goal-clear');
    expect(
      remove.evaluate().isEmpty ||
          tester.widget<FsButton>(remove).onPressed == null,
      isTrue,
    );
  });

  testWidgets('a save that fails keeps the number he had and what he typed, '
      'and says so', (tester) async {
    final app = await pumpApp(tester);
    await openTab(tester, 'Fuel');
    await tapVisible(tester, _more);
    fuelOf(app).failWrites = true;
    await typeInto(tester, _field('Ounces to add'), '20');
    await tapVisible(tester, _key('fs-water-add-amount'));
    expect(find.text('8 oz'), findsOneWidget);
    expect(find.text(fuelNotSavedNotice), findsOneWidget);
    expect(
      tester.widget<TextField>(_field('Ounces to add')).controller!.text,
      '20',
    );
    await tapVisible(tester, _fast);
    expect(tester.widget<Switch>(_fast).value, isFalse);
    // Each failure stands on its own card.
    expect(find.text(fuelNotSavedNotice), findsNWidgets(2));

    fuelOf(app).failWrites = false;
    await tapVisible(tester, _fast);
    expect(find.text(fuelNotSavedNotice), findsOneWidget);
    await tapVisible(tester, _key('fs-water-add-amount'));
    expect(find.text('28 oz'), findsOneWidget);
    expect(_problem, findsNothing);
  });

  testWidgets('two quick taps both count, also while the first is being '
      'saved, and an amount typed meanwhile stays', (tester) async {
    final app = await pumpApp(tester);
    await openTab(tester, 'Fuel');
    await typeInto(tester, _field('Ounces to add'), '20');
    fuelOf(app).hold();
    await tester.ensureVisible(_more);
    await tester.tap(_key('fs-water-add-amount'));
    await tester.pump();
    await tester.tap(_more);
    await tester.tap(_more);
    await tester.enterText(_field('Ounces to add'), '5');
    await tester.pump();
    fuelOf(app).release();
    await tester.pumpAndSettle();
    expect(find.text('36 oz'), findsOneWidget);
    expect(
      tester.widget<TextField>(_field('Ounces to add')).controller!.text,
      '5',
    );
  });

  testWidgets('an amount typed yesterday is not carried into today', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    await pumpApp(tester, clock: clock);
    await openTab(tester, 'Fuel');
    await typeInto(tester, _field('Ounces to add'), '20');
    clock.time = DateTime(2026, 11, 11, 0, 1);
    await backgroundAndResume(tester);
    expect(
      tester.widget<TextField>(_field('Ounces to add')).controller!.text,
      isEmpty,
    );
    expect(
      tester.widget<FsButton>(_key('fs-water-add-amount')).onPressed,
      isNull,
    );
  });

  testWidgets('if Fuel cannot be read, Today still opens and Fuel offers to '
      'try again', (tester) async {
    final store = testStore();
    final fuel = store.fuel as TestFuelRepository..failReads = true;
    await pumpApp(tester, store: store);
    await showBox(tester, 't_water');
    expect(tester.widget<FsBoxRow>(box('t_water')).checked, isFalse);
    expect(
      tester.widget<FsBoxRow>(box('t_water')).subtitle,
      'Your water could not be read. Tap to open Fuel',
    );
    await openTab(tester, 'Fuel');
    expect(find.text('Fuel could not be read on this phone.'), findsOneWidget);
    // Given to a screen reader as a live region. That it is spoken is NOT
    // VERIFIED here.
    final handle = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(find.text('Fuel could not be read on this phone.'))
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    handle.dispose();
    fuel.failReads = false;
    await tapVisible(tester, _key('fs-fuel-retry'));
    expect(find.text('0 oz'), findsOneWidget);
  });

  testWidgets('his goal cannot be read while his water is still being read: '
      'Today and Fuel say so and do not wait', (tester) async {
    final store = testStore();
    store.fuel as TestFuelRepository
      ..slowFrom = _today
      ..failGoalReads = true;
    await pumpApp(tester, store: store);
    await showBox(tester, 't_water');
    expect(
      tester.widget<FsBoxRow>(box('t_water')).subtitle,
      'Your water could not be read. Tap to open Fuel',
    );
    await openTab(tester, 'Fuel');
    expect(find.text('Fuel could not be read on this phone.'), findsOneWidget);
  });

  testWidgets('his goal is set, changed and removed in Settings, and a save '
      'that fails says so', (tester) async {
    final app = await pumpApp(tester);
    await openSettings(tester);
    await tester.ensureVisible(_saveGoal);
    final field = _field('Daily water goal in ounces');
    // Typing alone sets nothing.
    await typeInto(tester, field, '90');
    expect(find.text('No daily goal set.'), findsOneWidget);
    fuelOf(app).failWrites = true;
    await tapVisible(tester, _saveGoal);
    expect(_key('fs-water-goal-not-saved'), findsOneWidget);
    expect(find.text('No daily goal set.'), findsOneWidget);
    fuelOf(app).failWrites = false;
    await tapVisible(tester, _saveGoal);
    expect(_key('fs-water-goal-not-saved'), findsNothing);
    expect(find.text('90 oz a day'), findsOneWidget);
    await typeInto(tester, field, '64');
    await tapVisible(tester, _saveGoal);
    expect(find.text('64 oz a day'), findsOneWidget);
    await tapVisible(tester, _key('fs-water-goal-clear'));
    expect(find.text('No daily goal set.'), findsOneWidget);
  });

  testWidgets('a goal that cannot be read is not called none, cannot be '
      'replaced unseen, and can be read again', (tester) async {
    final store = testStore();
    final fuel = store.fuel as TestFuelRepository;
    await fuel.setWaterGoal(store.ownerId, 64);
    fuel.failGoalReads = true;
    await pumpApp(tester, store: store);
    await openSettings(tester);
    expect(
      find.text('Your goal could not be read on this phone.'),
      findsOneWidget,
    );
    await typeInto(tester, _field('Daily water goal in ounces'), '90');
    expect(tester.widget<FsButton>(_saveGoal).onPressed, isNull);
    fuel.failGoalReads = false;
    await tapVisible(tester, _key('fs-water-goal-retry'));
    expect(find.text('64 oz a day'), findsOneWidget);
  });

  testWidgets('where nothing is kept after the app closes, the goal says so', (
    tester,
  ) async {
    await pumpApp(tester, store: LocalStore.inMemory());
    await openSettings(tester);
    await tester.ensureVisible(_saveGoal);
    expect(
      find.descendant(
        of: find.byType(WaterGoalCard),
        matching: find.text(notSavedNotice),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a goal raised above today\'s water unchecks Hydrate, and one '
      'lowered to it checks it again', (tester) async {
    final app = await pumpApp(tester);
    final fuel = app.store.fuel;
    final owner = app.store.ownerId;
    await fuel.changeWater(owner, _today, 64);
    for (final (goal, met) in <(int?, bool)>[
      (64, true),
      (65, false),
      (60, true),
      (null, false),
    ]) {
      await fuel.setWaterGoal(owner, goal);
      await tester.pumpAndSettle();
      await showBox(tester, 't_water');
      expect(
        tester.widget<FsBoxRow>(box('t_water')).checked,
        met,
        reason: '$goal',
      );
    }
  });

  testWidgets('a screen reader hears the total as numbers, can add and take '
      'back water and fast, and is told of a failed save', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await pumpApp(tester);
    await setGoal(tester, '16');
    await openTab(tester, 'Fuel');
    final total = _key('fs-water-total');
    expect(
      tester.getSemantics(total),
      isSemantics(label: 'Water today: 0 of 16 ounces'),
    );
    await semanticsTap(tester, find.bySemanticsLabel('Add 8 ounces'));
    await tester.pumpAndSettle();
    await semanticsTap(tester, find.bySemanticsLabel('Add 8 ounces'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(total),
      isSemantics(label: 'Water today: 16 of 16 ounces. Goal met'),
    );
    await semanticsTap(tester, find.bySemanticsLabel('Fasting today'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(_fast).value, isTrue);
    fuelOf(app).failWrites = true;
    await semanticsTap(tester, find.bySemanticsLabel('Take back 8 ounces'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_problem),
      isSemantics(label: fuelNotSavedNotice, isLiveRegion: true),
    );
    handle.dispose();
  });

  for (final (size, scale) in <(Size, double)>[
    (Size(390, 844), 1.3),
    (Size(375, 667), 3.12),
  ]) {
    testWidgets('at $scale times the text size on ${size.width.round()} points '
        'everything is in reach and nothing overflows', (tester) async {
      await pumpApp(tester, size: size, textScale: scale);
      await openTab(tester, 'Fuel');
      await tapVisible(tester, _key('fs-water-set-goal'));
      final goal = _field('Daily water goal in ounces');
      await typeInto(tester, goal, '101');
      await tapVisible(tester, _saveGoal);
      expect(find.text('101 oz a day'), findsOneWidget);
      await tapVisible(tester, _key('fs-water-goal-clear'));
      expect(find.text('No daily goal set.'), findsOneWidget);
      await typeInto(tester, goal, '101');
      await tapVisible(tester, _saveGoal);
      await openTab(tester, 'Fuel');
      await typeInto(tester, _field('Ounces to add'), '100');
      await tapVisible(tester, _key('fs-water-add-amount'));
      expect(find.text('100 of 101 oz'), findsOneWidget);
      for (var i = 0; i < 12; i++) {
        await tapVisible(tester, _less);
      }
      await tapVisible(tester, _more);
      expect(find.text('12 of 101 oz'), findsOneWidget);
      await tapVisible(tester, _less);
      await tapVisible(tester, _fast);
      expect(tester.widget<Switch>(_fast).value, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}

/// A day store whose day is not read until [gate] completes.
class _SlowDays extends TestDayRepository {
  _SlowDays(this.gate);

  final Future<void> gate;

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) async* {
    await gate;
    yield* super.watchDay(ownerId, day);
  }
}

/// A day store that keeps every completion the app tried to save.
class _SeenDays extends TestDayRepository {
  final List<CompletionEvent> seen = <CompletionEvent>[];

  @override
  Future<RecordOutcome> record(CompletionEvent event) {
    seen.add(event);
    return super.record(event);
  }
}
