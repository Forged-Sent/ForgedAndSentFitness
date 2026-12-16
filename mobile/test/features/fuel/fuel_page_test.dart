import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/fuel/domain/fuel_day.dart';
import 'package:forged_and_sent/src/features/fuel/presentation/fuel_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/data/day_repository.dart';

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

    await openTab(tester, 'Fuel');
    await tapVisible(tester, _more);
    await tapVisible(tester, _more);
    expect(find.text('16 of 16 oz'), findsOneWidget);
    expect(find.text('Goal met'), findsOneWidget);
    await openTab(tester, 'Today');
    await showBox(tester, 't_water');
    expect(hydrate().checked, isTrue);
    expect(hydrate().subtitle, 'Water goal met');

    await openTab(tester, 'Fuel');
    await tapVisible(tester, _less);
    await openTab(tester, 'Today');
    await showBox(tester, 't_water');
    expect(hydrate().checked, isFalse);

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
    expect(find.text(fuelNotSavedNotice), findsOneWidget);

    fuelOf(app).failWrites = false;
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
    fuel.failReads = false;
    await tapVisible(tester, _key('fs-fuel-retry'));
    expect(find.text('0 oz'), findsOneWidget);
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

  testWidgets('a screen reader hears the total as numbers, can do it all, '
      'and is told of a failed save', (tester) async {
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
      final app = await pumpApp(tester, size: size, textScale: scale);
      await app.store.fuel.setWaterGoal(app.store.ownerId, 101);
      await openTab(tester, 'Fuel');
      await tapVisible(tester, _more);
      expect(find.text('8 of 101 oz'), findsOneWidget);
      await tapVisible(tester, _less);
      await tapVisible(tester, _fast);
      expect(tester.widget<Switch>(_fast).value, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
