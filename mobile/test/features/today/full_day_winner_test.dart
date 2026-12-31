import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

// The full-day dialog opens only if the day is still full in the store at
// that moment (choice A of the decision 2026-12-06-today-mission-complete).
// The store's day is the one rule R2 works out, which is not always what the
// event stored last asked for.

const String _owner = 'local-test';

/// Sunday, the rest day of the plan from Monday, November 9: Amen alone makes
/// the day full.
const LocalDate _sunday = LocalDate(2026, 11, 15);

final Finder _dialog = find.byKey(const ValueKey<String>('fs-full-day-dialog'));
final Finder _line = find.byKey(
  const ValueKey<String>('fs-full-day'),
  skipOffstage: false,
);

/// Sunday's devotional as his other phone sent it: Amen when [done], else an
/// undo, with the chain length it carries (rule R2).
CompletionEvent _sent(
  String id,
  int chain, {
  required bool done,
  String? replaces,
}) => CompletionEvent(
  id: eid(id),
  ownerId: _owner,
  day: _sunday,
  item: DayItems.devotional,
  done: done,
  tappedAtUtc: DateTime.utc(2026, 11, 15, 9, chain),
  utcOffset: Duration.zero,
  replacesEventId: replaces == null ? null : eid(replaces),
  chainLength: chain,
);

/// Amen, its undo, and Amen again: a chain of three checks the box.
List<CompletionEvent> _checkedByThree() => <CompletionEvent>[
  _sent('amen', 1, done: true),
  _sent('undo', 2, done: false, replaces: 'amen'),
  _sent('again', 3, done: true, replaces: 'undo'),
];

/// An undo his other phone made of the first Amen before it heard of the
/// rest. It is stored last, and loses to the longer chain under R2.
CompletionEvent _lateUndo() =>
    _sent('late-undo', 2, done: false, replaces: 'amen');

void main() {
  setUpAll(loadAppFonts);

  /// The plan from Monday, November 9, and [arrived] stored batch by batch,
  /// then the app opened on Sunday morning.
  Future<AppHarness> openOnSunday(
    WidgetTester tester,
    List<List<CompletionEvent>> arrived, {
    SettingsRepository? settings,
    TestDayRepository? days,
  }) async {
    final store = testStore(settings: settings, days: days);
    await tester.runAsync(() async {
      await store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
      );
      for (final batch in arrived) {
        await store.days.storeArrived(store.ownerId, batch);
      }
    });
    return pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 15, 9)),
    );
  }

  testWidgets('a late undo from his other phone that lost to a longer chain '
      'does not keep the dialog away: his box is checked', (tester) async {
    final app = await openOnSunday(tester, <List<CompletionEvent>>[
      _checkedByThree(),
      <CompletionEvent>[_lateUndo()],
    ]);
    // The event stored last asks for the box to be clear; R2 keeps it
    // checked.
    final events = await app.savedEvents(tester, _sunday, DayItems.devotional);
    expect(events.last.id, eid('late-undo'));
    expect(events.last.done, isFalse);
    final day = await app.savedDay(tester, _sunday);
    expect(day.isDone(DayItems.devotional), isTrue);
    expect(day.items[DayItems.devotional]!.latestEventId, eid('again'));

    expect(_line, findsOneWidget);
    expect(_dialog, findsOneWidget);
    expect(await app.store.settings.fullDayShownOn(_sunday), isTrue);
  });

  testWidgets('nor when that undo arrives while the dialog is on its way', (
    tester,
  ) async {
    final settings = _GatedSettings()..gate = Completer<void>();
    final app = await openOnSunday(tester, <List<CompletionEvent>>[
      _checkedByThree(),
    ], settings: settings);
    expect(_line, findsOneWidget);
    expect(_dialog, findsNothing);

    await tester.runAsync(
      () => app.store.days.storeArrived(app.ownerId, <CompletionEvent>[
        _lateUndo(),
      ]),
    );
    await tester.pumpAndSettle();
    settings.gate!.complete();
    settings.gate = null;
    await tester.pumpAndSettle();
    expect(_dialog, findsOneWidget);
    expect(await settings.fullDayShownOn(_sunday), isTrue);
  });

  testWidgets('but an undo from his other phone that wins under R2 keeps it '
      'away, also before Today has heard of it', (tester) async {
    final settings = _GatedSettings()..gate = Completer<void>();
    final days = _HeardLate();
    final app = await openOnSunday(
      tester,
      <List<CompletionEvent>>[
        <CompletionEvent>[_sent('amen', 1, done: true)],
      ],
      settings: settings,
      days: days,
    );
    expect(_line, findsOneWidget);

    days.gate = Completer<void>();
    await tester.runAsync(
      () => app.store.days.storeArrived(app.ownerId, <CompletionEvent>[
        _sent('undo', 2, done: false, replaces: 'amen'),
      ]),
    );
    await tester.pumpAndSettle();
    // Today still shows the day full: it has not heard of the undo.
    expect(_line, findsOneWidget);
    settings.gate!.complete();
    settings.gate = null;
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);

    days.gate!.complete();
    days.gate = null;
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(_line, findsNothing);
    expect(await settings.fullDayShownOn(_sunday), isFalse);
  });
}

/// Settings whose day of the last dialog is read only once [gate] opens.
class _GatedSettings extends MemorySettingsRepository {
  _GatedSettings() : super(firstOrdersGone: true);

  Completer<void>? gate;

  @override
  Future<bool> fullDayShownOn(LocalDate day) async {
    await gate?.future;
    return super.fullDayShownOn(day);
  }
}

/// Days whose changes Today hears of only once [gate] opens.
class _HeardLate extends TestDayRepository {
  Completer<void>? gate;

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) =>
      super.watchDay(ownerId, day).asyncMap((DayRecord record) async {
        await gate?.future;
        return record;
      });
}
