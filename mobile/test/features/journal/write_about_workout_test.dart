import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart';
import 'package:forged_and_sent/src/features/journal/presentation/write_it_down.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';

/// "Write about this workout" on a finished workout's summary (record
/// `2026-12-06-journal-write-about-a-workout`, choice A).

/// The lifting day the tests stand on.
const LocalDate _monday = LocalDate(2026, 11, 9);
final DateTime _evening = DateTime(2026, 11, 9, 18);

const String _question = 'Workout, Mon, Nov 9: Full Body A: Back Squat';

final Finder _write = find.byKey(
  const ValueKey<String>('fs-workout-write-about'),
);
final Finder _wrote = find.byKey(
  const ValueKey<String>('fs-workout-wrote-about'),
);

/// Whether [text] holds any part of the workout's title, in any case, plain
/// or as an address would have it.
bool _namesIt(String text) => RegExp(
  'full(%20|\\+| )*body|back(%20|\\+| )*squat',
  caseSensitive: false,
).hasMatch(text);

/// A journal that keeps nothing once the app closes, as the web preview's.
class _NotKept extends TestJournalRepository {
  @override
  bool get durable => false;
}

/// Walks the workout page from its top to its foot and expects the button
/// at no stop: only a finished workout has it.
Future<void> _expectNoButton(WidgetTester tester, String when) async {
  final position = tester.state<ScrollableState>(workoutScrollable).position;
  position.jumpTo(0);
  await tester.pumpAndSettle();
  while (true) {
    expect(_write, findsNothing, reason: when);
    if (position.pixels >= position.maxScrollExtent) break;
    position.jumpTo(
      (position.pixels + 250).clamp(0, position.maxScrollExtent).toDouble(),
    );
    await tester.pumpAndSettle();
  }
  position.jumpTo(0);
  await tester.pumpAndSettle();
}

/// Starts today's workout, logs one set and finishes it.
Future<AppHarness> _finished(
  WidgetTester tester, {
  TestJournalRepository? journal,
  double textScale = 1,
}) async {
  final app = await pumpApp(
    tester,
    clock: TestClock(_evening),
    textScale: textScale,
    store: journal == null ? null : testStore(journal: journal),
  );
  await openTodaysWorkout(tester);
  await _expectNoButton(tester, 'before the start');
  await startWorkout(tester);
  await typeNumber(tester, repsField(0, 0), '5');
  await typeNumber(tester, weightField(0, 0), '135');
  await _expectNoButton(tester, 'while it is in progress');
  await showOnWorkoutPage(tester, finishWorkoutButton);
  await tester.tap(finishWorkoutButton);
  await tester.pumpAndSettle();
  await tapVisible(
    tester,
    find.byKey(const ValueKey<String>('fs-finish-anyway')),
  );
  return app;
}

Future<void> _openEntry(WidgetTester tester) async {
  await showOnWorkoutPage(tester, _write);
  await tester.tap(_write);
  await tester.pumpAndSettle();
  expect(find.byType(JournalEntryPage), findsOneWidget);
}

String _typed(WidgetTester tester) =>
    tester.widget<TextField>(entryBox).controller!.text;

/// Everything the store holds of the workout, field by field.
String _all(WorkoutSession session) => <Object?>[
  session.id,
  session.ownerId,
  session.day,
  session.program,
  session.planDay,
  session.planWeek,
  session.title,
  session.sessionType,
  session.minutes,
  session.startedAtUtc,
  session.startUtcOffset,
  session.finishedAtUtc,
  session.finishUtcOffset,
  session.finishEventId,
  session.superset,
  for (final exercise in session.exercises) ...<Object?>[
    exercise.id,
    exercise.position,
    exercise.movementId,
    exercise.name,
    exercise.prescription,
    exercise.measure,
    exercise.weightMode,
    exercise.restBaseSeconds,
    exercise.restEndsAtUtc,
    exercise.restPausedSeconds,
    for (final set in exercise.sets) ...<Object?>[
      set.id,
      set.position,
      set.target,
      set.reps,
      set.weightLb,
      set.ticked,
    ],
  ],
].join('|');

void main() {
  setUpAll(loadAppFonts);

  for (final replayRoute in [false, true]) {
    testWidgets(
      replayRoute
          ? 'write about route history cannot open for a replacement store'
          : 'a retained write about tap cannot open for a replacement store',
      (tester) async {
        final app = await _finished(tester);
        final replacement = testStore();
        expect(replacement.ownerId, app.ownerId);
        await showOnWorkoutPage(tester, _write);
        final context = tester.element(find.byType(WorkoutPage));
        final router = GoRouter.of(context);
        final container = ProviderScope.containerOf(context, listen: false);
        final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
        final write = tester.widget<FsButton>(_write).onPressed!;
        GoRouterState? route;
        if (replayRoute) {
          await _openEntry(tester);
          expect(find.text(_question), findsOneWidget);
          route = router.state;
          router.go('/train');
          await tester.pumpAndSettle();
        }

        container.updateOverrides([
          localStoreProvider.overrideWithValue(replacement),
          ...scope.overrides.skip(1),
        ]);
        if (route == null) {
          write();
        } else {
          await tester.pumpAndSettle();
          router.go(route.uri.toString(), extra: route.extra);
        }
        await tester.pumpAndSettle();

        expect(find.text(_question), findsNothing);
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(find.byType(WorkoutPage), findsOneWidget);
        expect(entryBox, findsNothing);
        expect(
          await tester.runAsync(
            () => replacement.journal.watchEntries(replacement.ownerId).first,
          ),
          isEmpty,
        );
      },
    );
  }

  test('the question line names the day and the title', () {
    expect(
      const AboutWorkout(
        day: LocalDate(2026, 12, 8),
        title: 'Full Body A',
      ).question,
      'Workout, Tue, Dec 8: Full Body A',
    );
  });

  testWidgets('the button opens an empty private entry with the workout as '
      'its question; saved, it is an ordinary entry and the workout is as it '
      'was', (tester) async {
    final app = await _finished(tester);
    Future<(String, String)> workoutAndBoxes() async => (
      _all((await app.savedSession(tester, _monday))!),
      (await app.savedDoneDays(tester)).toString(),
    );
    final before = await workoutAndBoxes();

    await _openEntry(tester);
    expect(find.text(_question), findsOneWidget);
    expect(find.text(JournalEntryText.private), findsOneWidget);
    expect(_typed(tester), isEmpty);
    expect(entryDelete, findsNothing);
    // Opening it stores nothing.
    expect(await app.savedJournal(tester), isEmpty);

    await typeInto(tester, entryBox, 'The last set was a fight.');
    await tapVisible(tester, entrySave);

    // Back on the summary, which says it is saved and shows none of it.
    expect(find.byType(WorkoutPage), findsOneWidget);
    await showOnWorkoutPage(tester, _wrote);
    expect(tester.widget<Text>(_wrote).data, WriteItDownText.saved);
    expect(find.textContaining('The last set was a fight.'), findsNothing);

    final entry = (await app.savedJournal(tester)).single;
    expect(entry.source, JournalSource.workout);
    expect(entry.prompt, _question);
    expect(entry.text, 'The last set was a fight.');
    expect(entry.ownerId, app.ownerId);
    expect(entry.day, _monday);
    expect(entry.revision, 1);
    expect(await workoutAndBoxes(), before, reason: 'after the save');

    // It stands in his journal like any other, and can be changed and
    // deleted there.
    await openTab(tester, 'Walk');
    expect(find.byType(JournalPage), findsOneWidget);
    expect(find.text('TODAY · WORKOUT'), findsOneWidget);
    await tester.tap(
      find.byKey(ValueKey<String>('fs-journal-entry-${entry.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.text(_question), findsOneWidget);
    await typeInto(tester, entryBox, 'The last set was a fight. I won.');
    await tapVisible(tester, entrySave);
    final changed = (await app.savedJournal(tester)).single;
    expect(changed.text, 'The last set was a fight. I won.');
    expect(changed.source, JournalSource.workout);
    expect(changed.prompt, _question);
    expect(await workoutAndBoxes(), before, reason: 'after the change');
    await tester.tap(
      find.byKey(ValueKey<String>('fs-journal-entry-${entry.id}')),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, entryDelete);
    await tapVisible(tester, entryDelete);
    expect(await app.savedJournal(tester), isEmpty);
    expect(await workoutAndBoxes(), before, reason: 'after the delete');

    // The summary no longer speaks of an entry that may be gone.
    await openTab(tester, 'Train');
    await showOnWorkoutPage(tester, _write);
    expect(_wrote, findsNothing);
  });

  testWidgets('Close, the page bar\'s Back and the phone\'s Back all return to '
      'the workout, store nothing and claim nothing', (tester) async {
    final app = await _finished(tester);
    final leave = <String, Future<void> Function()>{
      'Close': () => tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-entry-close')),
      ),
      'Back': () async {
        await tester.tap(find.bySemanticsLabel('Back'));
        await tester.pumpAndSettle();
      },
      'the phone\'s Back': () => systemBack(tester),
    };
    for (final MapEntry(:key, :value) in leave.entries) {
      await _openEntry(tester);
      await typeInto(tester, entryBox, 'Never mind.');
      await value();
      expect(find.byType(JournalEntryPage), findsNothing, reason: key);
      expect(find.byType(WorkoutPage), findsOneWidget, reason: key);
      expect(_wrote, findsNothing, reason: key);
    }
    expect(await app.savedJournal(tester), isEmpty);
  });

  testWidgets('a second entry is a separate one, and leaving without saving '
      'takes the "Saved" line away', (tester) async {
    final app = await _finished(tester);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'One.');
    await tapVisible(tester, entrySave);
    await _openEntry(tester);
    expect(_typed(tester), isEmpty);
    await typeInto(tester, entryBox, 'Two.');
    await tapVisible(tester, entrySave);
    expect(
      (await app.savedJournal(tester)).map((entry) => entry.text).toSet(),
      <String>{'One.', 'Two.'},
    );
    await showOnWorkoutPage(tester, _wrote);
    await _openEntry(tester);
    await systemBack(tester);
    expect(_wrote, findsNothing);
  });

  testWidgets('a save that fails keeps him on the page with his words; the '
      'retry makes one entry, still about the workout', (tester) async {
    final journal = TestJournalRepository()..failWrites = true;
    final app = await _finished(tester, journal: journal);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Will not save at first.');
    await tapVisible(tester, entrySave);
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(tester.widget<Text>(entryMessage).data, JournalEntryText.failed);
    expect(_typed(tester), 'Will not save at first.');
    expect(await app.savedJournal(tester), isEmpty);

    // Midnight passes between the two tries: the entry is filed under the
    // day of the first (Q9), and its question still names the workout's.
    app.clock.time = DateTime(2026, 11, 10, 0, 5);
    journal.failWrites = false;
    await tapVisible(tester, entrySave);
    expect(find.byType(WorkoutPage), findsOneWidget);
    final entry = (await app.savedJournal(tester)).single;
    expect(entry.text, 'Will not save at first.');
    expect(entry.revision, 1);
    expect(entry.day, _monday);
    expect(entry.prompt, _question);
    expect(entry.source, JournalSource.workout);
  });

  testWidgets('written about after midnight, the entry is filed under the new '
      'day and names the workout\'s own', (tester) async {
    final app = await _finished(tester);
    app.clock.time = DateTime(2026, 11, 10, 0, 5);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Late.');
    await tapVisible(tester, entrySave);
    final entry = (await app.savedJournal(tester)).single;
    expect(entry.day, const LocalDate(2026, 11, 10));
    expect(entry.prompt, _question);
  });

  testWidgets('Close tapped in the same moment as Save does not lose his '
      'words when the save fails', (tester) async {
    final journal = TestJournalRepository()..gate = Completer<void>();
    await _finished(tester, journal: journal);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Two quick taps.');
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('fs-entry-close')),
    );
    await tester.pumpAndSettle();
    // No frame between the two.
    await tester.tap(entrySave);
    await tester.tap(find.byKey(const ValueKey<String>('fs-entry-close')));
    await tester.pumpAndSettle();
    journal.failWrites = true;
    journal.gate!.complete();
    journal.gate = null;
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(tester.widget<Text>(entryMessage).data, JournalEntryText.failed);
    expect(_typed(tester), 'Two quick taps.');
  });

  for (final (how, leave) in <(String, Future<void> Function(WidgetTester))>[
    ('the Train tab', (tester) => tester.tap(tab('Train'))),
    ('the phone\'s Back', (tester) => tester.binding.handlePopRoute()),
  ]) {
    testWidgets('$how tapped in the same moment as Save does not lose his '
        'words when the save fails', (tester) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      await _finished(tester, journal: journal);
      await _openEntry(tester);
      await typeInto(tester, entryBox, 'Two quick taps.');
      await tester.ensureVisible(entrySave);
      await tester.pumpAndSettle();
      // No frame between the two.
      await tester.tap(entrySave);
      await leave(tester);
      await tester.pumpAndSettle();
      journal.failWrites = true;
      journal.gate!.complete();
      journal.gate = null;
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(tester.widget<Text>(entryMessage).data, JournalEntryText.failed);
      expect(_typed(tester), 'Two quick taps.');
      // Once nothing is on its way the page lets him go again.
      await systemBack(tester);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.byType(JournalEntryPage), findsNothing);
    });
  }

  for (final (moment, awayFirst) in <(String, bool)>[
    ('the save is answered', false),
    ('he comes back to a page whose save is stored', true),
  ]) {
    testWidgets('another tab tapped in the same moment as $moment: he stays '
        'where he went, and Train tells him the next time', (tester) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      await _finished(tester, journal: journal);
      await _openEntry(tester);
      await typeInto(tester, entryBox, 'To and fro.');
      await tester.ensureVisible(entrySave);
      await tester.tap(entrySave);
      await tester.pump();
      if (awayFirst) {
        await tester.tap(tab('Today'));
        await tester.pumpAndSettle();
      }
      journal.gate!.complete();
      journal.gate = null;
      if (awayFirst) {
        await tester.pumpAndSettle();
        await tester.tap(tab('Train'));
      } else {
        await tester.idle();
      }
      // No frame between the two.
      await tester.tap(tab('Today'));
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);

      await openTab(tester, 'Train');
      expect(find.byType(JournalEntryPage), findsNothing);
      await showOnWorkoutPage(tester, _wrote);
      expect(tester.widget<Text>(_wrote).data, WriteItDownText.saved);
    });
  }

  testWidgets('an entry stored, and deleted in his journal before the answer '
      'came, is not called saved', (tester) async {
    final journal = TestJournalRepository()..answerGate = Completer<void>();
    final app = await _finished(tester, journal: journal);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Gone early.');
    await tester.ensureVisible(entrySave);
    await tester.tap(entrySave);
    await tester.pump();
    final answer = journal.answerGate!;
    journal.answerGate = null;
    await tester.tap(tab('Walk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gone early.'));
    await tester.pumpAndSettle();
    await tapVisible(tester, entryDelete);
    await tapVisible(tester, entryDelete);
    expect(await app.savedJournal(tester), isEmpty);
    // Back on Train, where the page still waits for its answer.
    await openTab(tester, 'Train');
    expect(find.byType(JournalEntryPage), findsOneWidget);
    answer.complete();
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsNothing);
    await showOnWorkoutPage(tester, _write);
    expect(_wrote, findsNothing);
  });

  testWidgets('the line that it is saved is said once: the same address and '
      'what came with it, opened again, do not say it', (tester) async {
    final app = await _finished(tester);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Said once.');
    await tapVisible(tester, entrySave);
    await showOnWorkoutPage(tester, _wrote);
    final router = GoRouter.of(tester.element(find.byType(WorkoutPage)));
    final route = router.state;
    expect(route.uri.toString(), '/train/workout/${_monday.iso}');

    await openTab(tester, 'Walk');
    await tester.tap(find.text('Said once.'));
    await tester.pumpAndSettle();
    await tapVisible(tester, entryDelete);
    await tapVisible(tester, entryDelete);
    expect(await app.savedJournal(tester), isEmpty);
    router.go('/train');
    await tester.pumpAndSettle();
    router.go(route.uri.toString(), extra: route.extra);
    await tester.pumpAndSettle();
    await showOnWorkoutPage(tester, _write);
    expect(_wrote, findsNothing);
  });

  testWidgets('an entry stored while he was in his journal and deleted there '
      'is not called saved when he comes back', (tester) async {
    final journal = TestJournalRepository()..gate = Completer<void>();
    final app = await _finished(tester, journal: journal);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Gone again.');
    await tester.ensureVisible(entrySave);
    await tester.tap(entrySave);
    await tester.pump();
    await tester.tap(tab('Walk'));
    await tester.pumpAndSettle();
    journal.gate!.complete();
    journal.gate = null;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gone again.'));
    await tester.pumpAndSettle();
    await tapVisible(tester, entryDelete);
    await tapVisible(tester, entryDelete);
    expect(await app.savedJournal(tester), isEmpty);
    await openTab(tester, 'Train');
    expect(find.byType(JournalEntryPage), findsNothing);
    await showOnWorkoutPage(tester, _write);
    expect(_wrote, findsNothing);
  });

  testWidgets('what he has typed is there when he comes back from another '
      'tab', (tester) async {
    await _finished(tester);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Half a thought');
    await openTab(tester, 'Today');
    expect(find.byType(TodayPage), findsOneWidget);
    await openTab(tester, 'Train');
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(_typed(tester), 'Half a thought');
    expect(find.text(_question), findsOneWidget);
  });

  testWidgets('the Workout box on Today brings him back to the entry he is '
      'writing, not to a Train page without it', (tester) async {
    await _finished(tester);
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Half a thought');
    await openTab(tester, 'Today');
    await showBox(tester, 't_workout');
    await tester.tap(box('t_workout'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(_typed(tester), 'Half a thought');

    // With no entry open it opens Train's first page, as before.
    await systemBack(tester);
    await openTab(tester, 'Today');
    await tester.tap(box('t_workout'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(WorkoutPage), findsNothing);
  });

  for (final fails in <bool>[false, true]) {
    testWidgets('a slow save that ${fails ? 'fails' : 'is stored'} while he '
        'is on Today leaves him there, and Train tells him', (tester) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      final app = await _finished(tester, journal: journal);
      await _openEntry(tester);
      await typeInto(tester, entryBox, 'Slow.');
      await tester.ensureVisible(entrySave);
      await tester.tap(entrySave);
      await tester.pump();
      await tester.tap(tab('Today'));
      await tester.pumpAndSettle();
      journal.failWrites = fails;
      journal.gate!.complete();
      journal.gate = null;
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);

      await showBox(tester, 't_workout');
      await tester.tap(box('t_workout'));
      await tester.pumpAndSettle();
      if (fails) {
        expect(tester.widget<Text>(entryMessage).data, JournalEntryText.failed);
        expect(_typed(tester), 'Slow.');
        expect(await app.savedJournal(tester), isEmpty);
      } else {
        expect(find.byType(JournalEntryPage), findsNothing);
        await showOnWorkoutPage(tester, _wrote);
        expect(tester.widget<Text>(_wrote).data, WriteItDownText.saved);
        expect(await app.savedJournal(tester), hasLength(1));
      }
    });
  }

  testWidgets('its address alone opens the workout, not an entry about '
      'nothing', (tester) async {
    await _finished(tester);
    final context = tester.element(find.byType(FsShell));
    GoRouter.of(context).go('/train/workout/${_monday.iso}/write');
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(WorkoutPage), findsOneWidget);
    GoRouter.of(context).go('/train/workout/never/write');
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
  });

  testWidgets('neither the workout\'s title nor his words are in the address '
      'or in anything sent to the phone, but what he types to the keyboard', (
    tester,
  ) async {
    const words = 'zqx-private-sentinel-5520';
    final sent = <(String, String)>[];
    final printed = <String>[];
    tester.binding.defaultBinaryMessenger.allMessagesHandler =
        (String channel, MessageHandler? handler, ByteData? message) {
          if (message != null) {
            sent.add((
              channel,
              utf8.decode(
                message.buffer.asUint8List(
                  message.offsetInBytes,
                  message.lengthInBytes,
                ),
                allowMalformed: true,
              ),
            ));
          }
          return handler?.call(message) ?? Future<ByteData?>.value();
        };
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.allMessagesHandler = null,
    );
    final oldPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) =>
        printed.add(message ?? '');
    Future<void> walk() async {
      // Both ways to print are heard, or the check below proves nothing.
      debugPrint('heard by debugPrint');
      // ignore: avoid_print
      print('heard by print');
      await _finished(tester);
      sent.clear();
      await _openEntry(tester);
      final address = GoRouter.of(
        tester.element(find.byType(JournalEntryPage)),
      ).state.uri.toString();
      expect(address, '/train/workout/${_monday.iso}/write');
      await typeInto(tester, entryBox, words);
      await tapVisible(tester, entrySave);
      expect(
        GoRouter.of(
          tester.element(find.byType(WorkoutPage)),
        ).state.uri.toString(),
        '/train/workout/${_monday.iso}',
      );
      // Opened again, the box tells the keyboard what it holds: that this
      // is seen shows the recorder can see his words at all.
      await openTab(tester, 'Walk');
      await tester.tap(find.text(words));
      await tester.pumpAndSettle();
      await tester.tap(entryBox);
      await tester.pumpAndSettle();
    }

    try {
      await runZoned(
        walk,
        zoneSpecification: ZoneSpecification(
          print: (Zone self, ZoneDelegate parent, Zone zone, String line) =>
              printed.add(line),
        ),
      );
    } finally {
      debugPrint = oldPrint;
    }
    expect(
      sent
          .where((message) => message.$2.contains(words))
          .map((message) => message.$1)
          .toSet(),
      <String>{'flutter/textinput'},
    );
    expect(
      sent.where((message) => message.$1 == 'flutter/navigation'),
      isNotEmpty,
      reason: 'the address is reported, so the check below can see it',
    );
    expect(
      sent.where((message) => _namesIt(message.$2)),
      isEmpty,
      reason: 'the title goes to no channel at all',
    );
    expect(
      printed,
      containsAll(<String>['heard by debugPrint', 'heard by print']),
    );
    expect(
      printed.where((line) => line.contains(words) || _namesIt(line)),
      isEmpty,
    );
  });

  testWidgets('where nothing is kept, the summary does not say "Saved"', (
    tester,
  ) async {
    final app = await _finished(tester, journal: _NotKept());
    await _openEntry(tester);
    expect(find.text(journalNotSavedNotice), findsOneWidget);
    await typeInto(tester, entryBox, 'For now.');
    await tapVisible(tester, entrySave);
    await showOnWorkoutPage(tester, _wrote);
    expect(tester.widget<Text>(_wrote).data, WriteItDownText.savedNotKept);
    expect((await app.savedJournal(tester)).single.text, 'For now.');
  });

  /// The words have the room they need: no line is dropped and none is
  /// wider than the box.
  void expectWhole(WidgetTester tester, Finder words) {
    final drawn = tester.renderObject<RenderParagraph>(words);
    expect(drawn.didExceedMaxLines, isFalse);
    expect(drawn.size.width, lessThanOrEqualTo(358));
  }

  testWidgets('at twice the text size the button and the line are drawn whole, '
      'and a screen reader gets both', (tester) async {
    final handle = tester.ensureSemantics();
    await _finished(tester, textScale: 2);
    await showOnWorkoutPage(tester, _write);
    expect(
      tester.getSemantics(find.bySemanticsLabel(writeAboutWorkout)),
      isSemantics(
        label: writeAboutWorkout,
        isButton: true,
        isHeader: false,
        hasTapAction: true,
      ),
    );
    expectWhole(
      tester,
      find.descendant(of: _write, matching: find.byType(RichText)),
    );
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Large.');
    await tapVisible(tester, entrySave);
    await showOnWorkoutPage(tester, _wrote);
    expect(
      tester.getSemantics(find.bySemanticsLabel(WriteItDownText.saved)),
      isSemantics(label: WriteItDownText.saved, isLiveRegion: true),
    );
    expectWhole(
      tester,
      find.descendant(of: _wrote, matching: find.byType(RichText)),
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
