import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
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

/// A journal that keeps nothing once the app closes, as the web preview's.
class _NotKept extends TestJournalRepository {
  @override
  bool get durable => false;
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
  await startWorkout(tester);
  await typeNumber(tester, repsField(0, 0), '5');
  await typeNumber(tester, weightField(0, 0), '135');
  expect(_write, findsNothing, reason: 'only a finished workout has it');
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

/// Everything the workout holds that a write could have changed.
Object _all(WorkoutSession session) => (
  session.id,
  session.title,
  session.day,
  session.finishedAtUtc,
  <Object>[
    for (final exercise in session.exercises)
      for (final set in exercise.sets)
        (exercise.id, exercise.name, set.id, set.reps, set.weightLb),
  ].join('|'),
);

void main() {
  setUpAll(loadAppFonts);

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
    final before = _all((await app.savedSession(tester, _monday))!);
    final eventsBefore = (await app.savedDoneDays(tester)).toString();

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
    expect(_all((await app.savedSession(tester, _monday))!), before);
    expect((await app.savedDoneDays(tester)).toString(), eventsBefore);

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
    await tester.tap(
      find.byKey(ValueKey<String>('fs-journal-entry-${entry.id}')),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, entryDelete);
    await tapVisible(tester, entryDelete);
    expect(await app.savedJournal(tester), isEmpty);
    expect(_all((await app.savedSession(tester, _monday))!), before);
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

    journal.failWrites = false;
    await tapVisible(tester, entrySave);
    expect(find.byType(WorkoutPage), findsOneWidget);
    final entry = (await app.savedJournal(tester)).single;
    expect(entry.prompt, _question);
    expect(entry.source, JournalSource.workout);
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
    try {
      await _finished(tester);
      sent.clear();
      await _openEntry(tester);
      final address = GoRouter.of(
        tester.element(find.byType(JournalEntryPage)),
      ).state.uri.toString();
      expect(address, '/train/workout/${_monday.iso}/write');
      await typeInto(tester, entryBox, words);
      await tapVisible(tester, entrySave);
      // Opened again, the box tells the keyboard what it holds: that this
      // is seen shows the recorder can see his words at all.
      await openTab(tester, 'Walk');
      await tester.tap(find.text(words));
      await tester.pumpAndSettle();
      await tester.tap(entryBox);
      await tester.pumpAndSettle();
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
      sent.where(
        (message) =>
            message.$1 == 'flutter/navigation' &&
            message.$2.contains('Full Body'),
      ),
      isEmpty,
    );
    expect(
      printed.where(
        (line) => line.contains(words) || line.contains('Full Body'),
      ),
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

  testWidgets('at twice the text size the button and the line are whole, and '
      'a screen reader gets both', (tester) async {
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
    await _openEntry(tester);
    await typeInto(tester, entryBox, 'Large.');
    await tapVisible(tester, entrySave);
    await showOnWorkoutPage(tester, _wrote);
    expect(
      tester.getSemantics(find.bySemanticsLabel(WriteItDownText.saved)),
      isSemantics(label: WriteItDownText.saved, isLiveRegion: true),
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
