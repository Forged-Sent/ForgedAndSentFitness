import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_text_area.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/creed.dart';
import 'package:forged_and_sent/src/features/today/presentation/creed_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

/// The My Mission box and his creed (record `2026-12-06-today-my-creed`,
/// choice A).

const LocalDate _today = LocalDate(2026, 11, 10);
const String _creed = 'Lead my family and train men who train others.';

Finder _key(String name) => find.byKey(ValueKey<String>('fs-creed-$name'));
final Finder _box = find.descendant(
  of: _key('box'),
  matching: find.byType(TextField),
);

FsBoxRow _row(WidgetTester tester) => tester.widget<FsBoxRow>(box('t_motto'));

String _message(WidgetTester tester) =>
    tester.widget<Text>(_key('message')).data!;

/// Settings that can be slow, refuse a save, or fail to be read.
class _Settings extends MemorySettingsRepository {
  _Settings({super.creed});

  bool failWrites = false;
  bool failReads = false;
  Completer<void>? gate;
  int attempts = 0;

  @override
  Stream<String?> watchCreed() => failReads
      ? Stream<String?>.error(StateError('refused'))
      : super.watchCreed();

  @override
  Future<void> setCreed(String creed) async {
    attempts++;
    await gate?.future;
    if (failWrites) throw const CreedNotStored();
    await super.setCreed(creed);
  }
}

/// Days whose saves can be slow.
class _SlowDays extends TestDayRepository {
  Completer<void>? gate;

  @override
  Future<RecordOutcome> record(
    CompletionEvent event, {
    bool alsoInState = false,
  }) async {
    await gate?.future;
    return super.record(event, alsoInState: alsoInState);
  }
}

/// Days that can be slow to read, or fail to be read.
class _HardToRead extends TestDayRepository {
  Completer<void>? gate;
  bool failReads = false;

  /// Completed to break the stream already being read.
  final Completer<void> breakNow = Completer<void>();

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) {
    final out = StreamController<DayRecord>();
    Future<void> start() async {
      await gate?.future;
      if (failReads) {
        out.addError(StateError('refused'));
        return;
      }
      final reading = super.watchDay(ownerId, day).listen(out.add);
      out.onCancel = reading.cancel;
      unawaited(
        breakNow.future.then((_) {
          if (!out.isClosed) out.addError(StateError('broken'));
        }),
      );
    }

    unawaited(start());
    return out.stream;
  }
}

class _DaysNotKept extends TestDayRepository {
  @override
  bool get durable => false;
}

Future<void> _open(WidgetTester tester) async {
  await showBox(tester, 't_motto');
  await tester.tap(box('t_motto'));
  await tester.pumpAndSettle();
  expect(find.byType(CreedPage), findsOneWidget);
}

Future<AppHarness> _withCreed(
  WidgetTester tester, {
  TestDayRepository? days,
  _Settings? settings,
  double textScale = 1,
  TestClock? clock,
}) => pumpApp(
  tester,
  textScale: textScale,
  clock: clock,
  store: testStore(
    days: days,
    settings: settings ?? _Settings(creed: _creed),
  ),
);

void main() {
  setUpAll(loadAppFonts);

  for (final sameId in [false, true]) {
    testWidgets('store replacement drops a private draft and its callback '
        '(same ID: $sameId)', (tester) async {
      const draft = 'Synthetic draft for store A.';
      const other = 'Synthetic creed for store B.';
      final first = await _withCreed(
        tester,
        settings: _Settings(creed: sameId ? null : _creed),
      );
      await _open(tester);
      if (!sameId) await tapVisible(tester, _key('change'));
      await typeInto(tester, _box, draft);
      final oldSave = tester.widget<FsButton>(_key('save')).onPressed!;
      final settings = _Settings(creed: other);
      final backing = testStore(settings: settings);
      final second = LocalStore(
        ownerId: sameId ? first.ownerId : 'other-owner',
        days: backing.days,
        journal: backing.journal,
        settings: settings,
        workouts: backing.workouts,
        close: backing.close,
      );

      await pumpApp(tester, store: second);
      oldSave();
      await tester.pumpAndSettle();
      expect(await tester.runAsync(() => settings.watchCreed().first), other);
      expect(find.textContaining(draft), findsNothing);
      expect(find.text('“$other”'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      final restarted = await pumpApp(tester, store: second);
      await _open(tester);
      expect(find.text('“$other”'), findsOneWidget);
      await tapVisible(tester, _key('change'));
      await typeInto(tester, _box, 'Store B can change its creed.');
      await tapVisible(tester, _key('save'));
      await tapVisible(tester, _key('complete'));
      expect(
        (await restarted.savedDay(tester, _today)).isDone(DayItems.creed),
        isTrue,
      );
    });
  }

  testWidgets('a retained Mark complete callback cannot check another store', (
    tester,
  ) async {
    await _withCreed(tester);
    await _open(tester);
    final oldMark = tester.widget<FsButton>(_key('complete')).onPressed!;
    final nextDays = _HardToRead()..gate = Completer<void>();
    try {
      final next = await _withCreed(
        tester,
        days: nextDays,
        settings: _Settings(creed: 'Only store B has these words.'),
      );
      expect(_key('complete'), findsNothing);
      oldMark();
      await tester.pumpAndSettle();
      expect(await next.savedEvents(tester, _today, DayItems.creed), isEmpty);
      nextDays.gate!.complete();
      await tester.pumpAndSettle();
      expect(_key('complete'), findsOneWidget);
    } finally {
      if (!nextDays.gate!.isCompleted) nextDays.gate!.complete();
    }
  });

  testWidgets(
    'a held old save cannot display its words in a replacement store',
    (tester) async {
      final settingsA = _Settings(creed: _creed)..gate = Completer<void>();
      const other = 'Synthetic replacement creed.';
      await _withCreed(tester, settings: settingsA);
      await _open(tester);
      await tapVisible(tester, _key('change'));
      await typeInto(tester, _box, 'Synthetic held draft.');
      await tapVisible(tester, _key('save'));
      expect(settingsA.attempts, 1);
      try {
        final settingsB = _Settings(creed: other);
        await _withCreed(tester, settings: settingsB);
        settingsA.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.textContaining('Synthetic held draft.'), findsNothing);
        expect(find.text('“$other”'), findsOneWidget);
        expect(
          await tester.runAsync(() => settingsB.watchCreed().first),
          other,
        );
      } finally {
        if (!settingsA.gate!.isCompleted) settingsA.gate!.complete();
      }
    },
  );

  testWidgets('a retained Undo cannot clear a replacement store check', (
    tester,
  ) async {
    await _withCreed(tester);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    await _open(tester);
    final oldUndo = tester.widget<FsButton>(_key('undo')).onPressed!;

    final nextDays = _HardToRead()..gate = Completer<void>();
    final replacement = testStore(
      days: nextDays,
      settings: _Settings(creed: _creed),
    );
    await nextDays.record(
      CompletionEvent.complete(
        id: eid('B-creed'),
        ownerId: replacement.ownerId,
        item: DayItems.creed,
        tappedAt: DateTime(2026, 11, 10, 8),
      ),
    );
    try {
      final next = await pumpApp(tester, store: replacement);
      expect(_key('undo'), findsNothing);
      oldUndo();
      await tester.pumpAndSettle();
      nextDays.gate!.complete();
      await tester.pumpAndSettle();
      expect(
        (await next.savedDay(tester, _today)).isDone(DayItems.creed),
        isTrue,
      );
      expect(
        await next.savedEvents(tester, _today, DayItems.creed),
        hasLength(1),
      );
      expect(_key('undo'), findsOneWidget);
    } finally {
      if (!nextDays.gate!.isCompleted) nextDays.gate!.complete();
    }
  });

  test('a creed is one line of at most eighty, without blank space around '
      'it', () {
    expect(Creed.clean('  Lead\n my   family.\n'), 'Lead my family.');
    expect(Creed.clean(' \n '), isNull);
    expect(Creed.clean('a' * 80), 'a' * 80);
    expect(Creed.clean('a' * 81), isNull);
  });

  test('a sentence of only invisible format characters is not a creed, and '
      'visible words, emoji and other scripts are kept as written', () {
    expect(Creed.clean('\u200B'), isNull);
    expect(Creed.clean(' \u200B\u200B \n'), isNull);
    expect(Creed.clean('\u200B\u200C\u200D\u200E\u200F'), isNull);
    expect(Creed.clean('\u2060\uFEFF\u00AD\u034F\u3164\uFE0F'), isNull);
    expect(Creed.clean('\u200B' * 5), isNull);
    for (final blank in [
      '\u2800',
      '\uFFF9\uFFFA\uFFFB',
      '\u{E0020}\u{E007F}',
      '\u{E0100}\u{E01EF}',
      '\u0000\u0008',
    ]) {
      expect(Creed.clean(' $blank '), isNull);
    }
    const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
    expect(Creed.clean(family), family);
    expect(
      Creed.clean('  $family  Stand\u200Bfirm '),
      '$family Stand\u200Bfirm',
    );
    expect(Creed.clean('\u200BLead\u200B'), '\u200BLead\u200B');
    // Persian writing keeps its zero-width non-joiner.
    const persian = '\u0645\u06CC\u200C\u062E\u0648\u0627\u0647\u0645';
    expect(Creed.clean(persian), persian);
    // The length rule is unchanged.
    expect(Creed.clean('a' * 80), 'a' * 80);
    expect(Creed.clean('a' * 81), isNull);
  });

  testWidgets('the first time the box opens a place to write it; written, it '
      'is there to read, and nothing is checked yet', (tester) async {
    final app = await _withCreed(tester, settings: _Settings());
    await showBox(tester, 't_motto');
    expect(_row(tester).title, 'My Mission');
    expect(_row(tester).subtitle, 'Say it today');
    expect(_row(tester).checked, isFalse);

    await _open(tester);
    expect(find.text(CreedText.write), findsOneWidget);
    expect(find.text(CreedText.private), findsOneWidget);
    expect(_key('complete'), findsNothing);
    expect(_key('cancel'), findsNothing);

    await tapVisible(tester, _key('save'));
    expect(_message(tester), CreedText.empty);

    await typeInto(tester, _box, '  $_creed \n');
    await tapVisible(tester, _key('save'));
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
    expect(find.text(CreedText.say), findsOneWidget);
    expect(_key('complete'), findsOneWidget);
    expect(
      await tester.runAsync(() => app.store.settings.watchCreed().first),
      _creed,
    );
    expect((await app.savedDay(tester, _today)).items, isEmpty);
  });

  testWidgets('"Mark complete" checks the box, the ring and Spirit count it, '
      'and "Mark not done" clears it', (tester) async {
    final app = await _withCreed(tester);
    expect(find.text('0/7'), findsOneWidget);
    await _open(tester);
    await tapVisible(tester, _key('complete'));

    expect(find.byType(TodayPage), findsOneWidget);
    await scrollTodayToTop(tester);
    expect(find.text('1/7'), findsOneWidget);
    expect(find.text('1 OF 2'), findsOneWidget);
    await showBox(tester, 't_motto');
    expect(_row(tester).checked, isTrue);
    expect(_row(tester).subtitle, 'Said today');
    // The event is the box, the day and ids: none of it is his words.
    final event = (await app.savedEvents(
      tester,
      _today,
      DayItems.creed,
    )).single;
    expect(event.done, isTrue);
    expect(event.day, _today);
    for (final id in <String?>[
      event.id,
      event.ownerId,
      event.replacesEventId,
    ]) {
      expect('$id', isNot(contains('family')));
    }
    expect((await app.savedDay(tester, _today)).items.keys, <String>[
      DayItems.creed,
    ]);
    // The streak is the devotional's alone (Q6).
    await scrollTodayToTop(tester);
    expect(find.text('START TODAY. GRACE FOR YESTERDAY.'), findsOneWidget);

    await _open(tester);
    expect(_key('complete'), findsNothing);
    await tapVisible(tester, _key('undo'));
    expect(find.byType(TodayPage), findsOneWidget);
    await scrollTodayToTop(tester);
    expect(find.text('0/7'), findsOneWidget);
    expect(
      (await app.savedDay(tester, _today)).isDone(DayItems.creed),
      isFalse,
    );
  });

  testWidgets('an invisible stored sentence offers the editor without an '
      'automatic write or a completion action', (tester) async {
    final settings = _Settings(creed: '\u200B');
    await _withCreed(tester, settings: settings);
    await _open(tester);
    expect(_box, findsOneWidget);
    expect(_key('complete'), findsNothing);
    expect(settings.attempts, isZero);
    expect(await tester.runAsync(() => settings.watchCreed().first), '\u200B');
  });

  testWidgets('the sentence is not on Today', (tester) async {
    await _withCreed(tester);
    await showBox(tester, 't_motto');
    expect(find.textContaining('Lead my family'), findsNothing);
  });

  testWidgets('he can change it; Cancel and Back keep the old one, and a '
      'change does not touch the day\'s check', (tester) async {
    final app = await _withCreed(tester);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    await _open(tester);

    await tapVisible(tester, _key('change'));
    expect(tester.widget<TextField>(_box).controller!.text, _creed);
    await typeInto(tester, _box, 'Another.');
    await tapVisible(tester, _key('cancel'));
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
    await tapVisible(tester, _key('change'));
    await typeInto(tester, _box, 'Another.');
    await systemBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);
    await _open(tester);
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');

    await tapVisible(tester, _key('change'));
    await typeInto(tester, _box, 'Stand firm.');
    await tapVisible(tester, _key('save'));
    expect(tester.widget<Text>(_key('words')).data, '“Stand firm.”');
    expect(
      await tester.runAsync(() => app.store.settings.watchCreed().first),
      'Stand firm.',
    );
    expect((await app.savedDay(tester, _today)).isDone(DayItems.creed), isTrue);
  });

  testWidgets('a sentence that cannot be saved stays in the box and he is '
      'told; the retry saves it', (tester) async {
    final settings = _Settings()..failWrites = true;
    await _withCreed(tester, settings: settings);
    await _open(tester);
    await typeInto(tester, _box, _creed);
    await tapVisible(tester, _key('save'));
    expect(_message(tester), CreedText.failed);
    expect(tester.widget<TextField>(_box).controller!.text, _creed);
    settings.failWrites = false;
    await tapVisible(tester, _key('save'));
    expect(_key('message'), findsNothing);
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
    expect(await tester.runAsync(() => settings.watchCreed().first), _creed);
  });

  testWidgets('while the sentence is being saved he stays on the page and a '
      'second tap saves nothing more', (tester) async {
    final settings = _Settings()..gate = Completer<void>();
    await _withCreed(tester, settings: settings);
    await _open(tester);
    await typeInto(tester, _box, _creed);
    await tester.tap(_key('save'));
    await tester.pump();
    await tester.tap(_key('save'), warnIfMissed: false);
    await systemBack(tester);
    await tester.tap(tab('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(CreedPage), findsOneWidget);
    expect(settings.attempts, 1);
    settings.gate!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
  });

  testWidgets('a tap on the tab, or Back, in the same moment as Save does not '
      'lose the sentence when the save fails', (tester) async {
    for (final leave in <Future<void> Function()>[
      () => tester.tap(tab('Today')),
      () => tester.binding.handlePopRoute(),
      () => tester.tap(find.bySemanticsLabel('Back')),
    ]) {
      final settings = _Settings()
        ..gate = Completer<void>()
        ..failWrites = true;
      await _withCreed(tester, settings: settings);
      await _open(tester);
      await typeInto(tester, _box, _creed);
      await tester.ensureVisible(_key('save'));
      await tester.pumpAndSettle();
      // No frame between the two.
      await tester.tap(_key('save'));
      await leave();
      await tester.pumpAndSettle();
      settings.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CreedPage), findsOneWidget);
      expect(_message(tester), CreedText.failed);
      expect(tester.widget<TextField>(_box).controller!.text, _creed);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Cancel tapped in the same moment as Save does not put away '
      'what he typed when the save fails', (tester) async {
    final settings = _Settings(creed: _creed)
      ..gate = Completer<void>()
      ..failWrites = true;
    await _withCreed(tester, settings: settings);
    await _open(tester);
    await tapVisible(tester, _key('change'));
    await typeInto(tester, _box, 'Stand firm.');
    await tester.ensureVisible(_key('cancel'));
    await tester.pumpAndSettle();
    // No frame between the two.
    await tester.tap(_key('save'));
    await tester.tap(_key('cancel'));
    await tester.pumpAndSettle();
    settings.gate!.complete();
    await tester.pumpAndSettle();
    expect(_message(tester), CreedText.failed);
    expect(tester.widget<TextField>(_box).controller!.text, 'Stand firm.');
  });

  testWidgets('a check that cannot be saved says so and checks nothing', (
    tester,
  ) async {
    final days = TestDayRepository()..failWrites = true;
    final app = await _withCreed(tester, days: days);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    expect(find.byType(CreedPage), findsOneWidget);
    expect(_message(tester), CreedText.failed);
    expect(find.text(CreedText.done.toUpperCase()), findsNothing);
    expect((await app.savedDay(tester, _today)).items, isEmpty);
    expect(await app.savedEvents(tester, _today, DayItems.creed), isEmpty);
    days.failWrites = false;
    await tapVisible(tester, _key('complete'));
    await scrollTodayToTop(tester);
    expect(find.text('1/7'), findsOneWidget);
    expect(await app.savedEvents(tester, _today, DayItems.creed), hasLength(1));
  });

  testWidgets('a check stored while he is on another tab does not take him '
      'away from there', (tester) async {
    final days = _SlowDays()..gate = Completer<void>();
    await _withCreed(tester, days: days);
    await _open(tester);
    await tester.tap(_key('complete'));
    await tester.pump();
    await openTab(tester, 'Walk');
    days.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsNothing);
    expect(find.byType(CreedPage), findsNothing);
    await openTab(tester, 'Today');
    expect(find.byType(TodayPage), findsOneWidget);
    await scrollTodayToTop(tester);
    expect(find.text('1/7'), findsOneWidget);
  });

  testWidgets('a tap just after midnight checks the new day, not the old one '
      '(Q9)', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await _withCreed(tester, clock: clock);
    await _open(tester);
    clock.time = DateTime(2026, 11, 11, 0, 0, 5);
    await tapVisible(tester, _key('complete'));
    expect((await app.savedDay(tester, _today)).items, isEmpty);
    expect(
      (await app.savedDay(
        tester,
        const LocalDate(2026, 11, 11),
      )).isDone(DayItems.creed),
      isTrue,
    );
    await scrollTodayToTop(tester);
    expect(find.text('1/7'), findsOneWidget);
  });

  testWidgets('the next day the box is open again and the sentence is the '
      'same', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 7));
    await _withCreed(tester, clock: clock);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    clock.time = DateTime(2026, 11, 11, 7);
    await backgroundAndResume(tester);
    await scrollTodayToTop(tester);
    expect(find.text('0/7'), findsOneWidget);
    await _open(tester);
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
    expect(_key('complete'), findsOneWidget);
  });

  testWidgets('a day that is slow to load, or cannot be, never shows the day '
      'before\'s check as this day\'s', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 7));
    final days = _HardToRead();
    final app = await _withCreed(tester, clock: clock, days: days);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    await _open(tester);
    expect(_key('undo'), findsOneWidget);

    days
      ..gate = Completer<void>()
      ..failReads = true;
    clock.time = DateTime(2026, 11, 11, 7);
    await backgroundAndResume(tester);
    expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
    expect(tester.widget<Text>(_key('state')).data, CreedText.loading);
    expect(_key('undo'), findsNothing);
    expect(_key('complete'), findsNothing);

    days.gate!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(_key('state')).data, CreedText.dayUnreadable);
    expect(_key('undo'), findsNothing);
    days
      ..gate = null
      ..failReads = false;
    await tapVisible(tester, _key('retry'));
    expect(_key('complete'), findsOneWidget);
    expect((await app.savedDay(tester, _today)).isDone(DayItems.creed), isTrue);
  });

  testWidgets('Today hides yesterday while the new day loads and if it fails', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 11, 10, 7));
    final days = _HardToRead();
    await _withCreed(tester, clock: clock, days: days);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    await scrollTodayToTop(tester);
    expect(find.text('1/7'), findsOneWidget);

    days
      ..gate = Completer<void>()
      ..failReads = true;
    clock.time = DateTime(2026, 11, 11, 0, 0, 5);
    await backgroundAndResume(tester);
    // The new date is never shown with yesterday's check.
    expect(find.text('TUESDAY, NOVEMBER 10'), findsNothing);
    expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
    expect(find.text('Loading today…'), findsOneWidget);
    expect(find.text('1/7'), findsNothing);
    expect(box('t_motto'), findsNothing);

    days.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
    expect(find.text('1/7'), findsNothing);
    expect(box('t_motto'), findsNothing);
    days
      ..gate = null
      ..failReads = false;
    await tapVisible(tester, find.text('TRY AGAIN'));
    expect(find.text('0/7'), findsOneWidget);
    expect(find.text('WEDNESDAY, NOVEMBER 11'), findsOneWidget);
  });

  testWidgets(
    'Today hides the previous store during replacement reads and retry',
    (tester) async {
      final settings = _Settings(creed: _creed);
      await settings.setShowPreviewPoints(true);
      final first = await _withCreed(tester, settings: settings);
      await _open(tester);
      await tapVisible(tester, _key('complete'));
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      expect(find.text('2/7'), findsOneWidget);
      expect(find.text('STREAK: 1 DAY'), findsWidgets);
      await showBox(tester, 't_motto');
      expect(_row(tester).checked, isTrue);
      expect(_row(tester).points, isNotNull);

      final nextDays = _HardToRead()
        ..gate = Completer<void>()
        ..failReads = true;
      try {
        final second = await _withCreed(tester, days: nextDays);
        expect(second.ownerId, first.ownerId);
        await scrollTodayToTop(tester);
        expect(find.text('Loading today…'), findsOneWidget);
        expect(find.text('2/7'), findsNothing);
        expect(find.text('STREAK: 1 DAY'), findsNothing);
        expect(box('t_motto'), findsNothing);
        expect(box('t_devo'), findsNothing);
        expect(box('t_workout'), findsNothing);

        nextDays.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.text('TRY AGAIN'), findsOneWidget);
        expect(find.text('2/7'), findsNothing);
        expect(box('t_motto'), findsNothing);

        nextDays
          ..gate = null
          ..failReads = false;
        await tapVisible(tester, find.text('TRY AGAIN'));
        expect(find.text('0/7'), findsOneWidget);
        await showBox(tester, 't_motto');
        expect(_row(tester).checked, isFalse);
        expect(_row(tester).points, isNull);
        await _open(tester);
        await tapVisible(tester, _key('complete'));
        expect(
          (await second.savedDay(tester, _today)).isDone(DayItems.creed),
          isTrue,
        );
      } finally {
        final pending = nextDays.gate;
        if (pending != null && !pending.isCompleted) pending.complete();
      }
    },
  );

  for (final id in ['t_motto', 't_devo', 't_workout']) {
    testWidgets('Today ignores a retained $id action after store replacement', (
      tester,
    ) async {
      final first = await _withCreed(tester);
      await showBox(tester, id);
      final open = tester.widget<FsBoxRow>(box(id)).onTap!;
      final second = await _withCreed(tester);
      expect(second.ownerId, first.ownerId);
      open();
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);
      expect(await second.savedEvents(tester, _today, DayItems.creed), isEmpty);
    });
  }

  for (final inCreed in [false, true]) {
    testWidgets('a retained day error stays off the replacement store '
        '(Creed: $inCreed)', (tester) async {
      final oldDays = _HardToRead()..failReads = !inCreed;
      final first = await _withCreed(tester, days: oldDays);
      if (inCreed) {
        await _open(tester);
        oldDays.breakNow.complete();
      }
      await tester.pumpAndSettle();
      final failure = find.text(
        inCreed ? CreedText.dayUnreadable : 'Today could not be loaded.',
      );
      final loading = find.text(inCreed ? CreedText.loading : 'Loading today…');
      final retry = inCreed
          ? _key('retry')
          : find.ancestor(
              of: find.text('TRY AGAIN'),
              matching: find.byType(FsButton),
            );
      expect(failure, findsOneWidget);
      final retryFromA = tester.widget<FsButton>(retry).onPressed!;
      final nextDays = _HardToRead()
        ..failReads = true
        ..gate = Completer<void>();
      try {
        final second = await _withCreed(tester, days: nextDays);
        expect(second.ownerId, first.ownerId);
        expect(loading, findsOneWidget);
        expect(failure, findsNothing);
        expect(retry, findsNothing);
        retryFromA();
        await tester.pumpAndSettle();
        expect(loading, findsOneWidget);

        nextDays.gate!.complete();
        await tester.pumpAndSettle();
        expect(loading, findsNothing);
        expect(failure, findsOneWidget);
        final retryFromB = tester.widget<FsButton>(retry).onPressed!;

        nextDays
          ..gate = null
          ..failReads = false;
        await tapVisible(tester, retry);
        expect(failure, findsNothing);
        expect(retry, findsNothing);
        if (inCreed) {
          expect(_key('complete'), findsOneWidget);
        } else {
          expect(find.text('0/7'), findsOneWidget);
        }

        // A retained retry should not reload a result that has since loaded.
        nextDays.failReads = true;
        retryFromB();
        await tester.pumpAndSettle();
        expect(failure, findsNothing);
      } finally {
        final pending = nextDays.gate;
        if (pending != null && !pending.isCompleted) pending.complete();
      }
    });
  }

  testWidgets('Back in the same moment as a save fails does not take the '
      'sentence away before he is told', (tester) async {
    final settings = _Settings()
      ..gate = Completer<void>()
      ..failWrites = true;
    await _withCreed(tester, settings: settings);
    await _open(tester);
    await typeInto(tester, _box, _creed);
    await tester.tap(_key('save'));
    await tester.pump();
    settings.gate!.complete();
    // The answer is in; no frame has been drawn since.
    await tester.idle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CreedPage), findsOneWidget);
    expect(_message(tester), CreedText.failed);
    expect(tester.widget<TextField>(_box).controller!.text, _creed);
    // Told, he can go.
    await systemBack(tester);
    expect(find.byType(CreedPage), findsNothing);
  });

  testWidgets('when the day being shown can no longer be read, no check is '
      'shown and he can try again', (tester) async {
    final days = _HardToRead();
    await _withCreed(tester, days: days);
    await _open(tester);
    expect(_key('complete'), findsOneWidget);
    days
      ..failReads = true
      ..breakNow.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(_key('state')).data, CreedText.dayUnreadable);
    expect(_key('complete'), findsNothing);
    expect(_key('retry'), findsOneWidget);
  });

  testWidgets('"Mark not done" clears the check it was drawn from, also when '
      'the day changes in the same moment', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final app = await _withCreed(tester, clock: clock);
    await _open(tester);
    await tapVisible(tester, _key('complete'));
    await _open(tester);
    final undo = tester.widget<FsButton>(_key('undo')).onPressed!;
    clock.time = DateTime(2026, 11, 11, 0, 0, 5);
    await backgroundAndResume(tester);
    undo();
    await tester.pumpAndSettle();
    expect(
      (await app.savedDay(tester, _today)).isDone(DayItems.creed),
      isFalse,
    );
    expect(
      await app.savedEvents(tester, _today.addDays(1), DayItems.creed),
      isEmpty,
    );
  });

  testWidgets('a sentence of only zero-width spaces is refused with the same '
      'line as an empty one, and his old creed is kept', (tester) async {
    final settings = _Settings(creed: _creed);
    final app = await _withCreed(tester, settings: settings);
    await _open(tester);
    await tapVisible(tester, _key('change'));
    await typeInto(tester, _box, '\u200B\u200B\u200B');
    await tapVisible(tester, _key('save'));
    expect(_message(tester), CreedText.empty);
    expect(settings.attempts, 0);
    expect(
      await tester.runAsync(() => app.store.settings.watchCreed().first),
      _creed,
    );
    await tapVisible(tester, _key('cancel'));
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');

    // The first time, too: nothing is stored and the box stays open.
    final fresh = _Settings();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    final app2 = await _withCreed(tester, settings: fresh);
    await _open(tester);
    await typeInto(tester, _box, '\u200B');
    await tapVisible(tester, _key('save'));
    expect(_message(tester), CreedText.empty);
    expect(fresh.attempts, 0);
    expect(
      await tester.runAsync(() => app2.store.settings.watchCreed().first),
      isNull,
    );
    expect(_box, findsOneWidget);
  });

  testWidgets('an emoji sequence with joiners is saved as written and is there '
      'when the page is opened again', (tester) async {
    const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
    const words = '$family Stand firm';
    final settings = _Settings();
    final app = await _withCreed(tester, settings: settings);
    await _open(tester);
    await typeInto(tester, _box, words);
    await tapVisible(tester, _key('save'));
    expect(tester.widget<Text>(_key('words')).data, '“$words”');
    expect(
      await tester.runAsync(() => app.store.settings.watchCreed().first),
      words,
    );
    await tapVisible(tester, _key('complete'));
    await _open(tester);
    expect(tester.widget<Text>(_key('words')).data, '“$words”');
  });

  testWidgets('the box stops at eighty as the rule counts them, so what it '
      'lets him write can be saved', (tester) async {
    await _withCreed(tester, settings: _Settings());
    await _open(tester);
    // An emoji counts as two, here and in the prototype.
    await typeInto(tester, _box, '😀' * 50);
    await tapVisible(tester, _key('save'));
    expect(tester.widget<Text>(_key('words')).data, '“${'😀' * 40}”');
  });

  testWidgets('a creed that cannot be read says so and offers no box to '
      'write over it; "Try again" reads it', (tester) async {
    final settings = _Settings(creed: _creed)..failReads = true;
    await _withCreed(tester, settings: settings);
    await _open(tester);
    expect(tester.widget<Text>(_key('state')).data, CreedText.unreadable);
    expect(_box, findsNothing);
    settings.failReads = false;
    await tapVisible(tester, _key('retry'));
    expect(tester.widget<Text>(_key('words')).data, '“$_creed”');
  });

  testWidgets('where nothing is kept the page says so', (tester) async {
    await _withCreed(tester, days: _DaysNotKept());
    await _open(tester);
    expect(find.text(CreedText.notKept), findsOneWidget);
  });

  testWidgets('saved, refused, changed and said, his sentence is in no '
      'address, no printed line and no channel message in plain text but the '
      'keyboard\'s, which is asked not to learn', (tester) async {
    const words = 'Zebra quartz stands firm.';
    const changed = 'Zebra quartz stands taller.';
    // Both sentences hold it.
    const marker = 'Zebra quartz';
    final carriers = <String>{};
    final printed = <String>[];
    tester.binding.defaultBinaryMessenger.allMessagesHandler =
        (String channel, MessageHandler? handler, ByteData? message) {
          if (message != null &&
              utf8
                  .decode(
                    message.buffer.asUint8List(
                      message.offsetInBytes,
                      message.lengthInBytes,
                    ),
                    allowMalformed: true,
                  )
                  .contains(marker)) {
            carriers.add(channel);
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
      debugPrint('heard by debugPrint');
      // ignore: avoid_print
      print('heard by print');
      final settings = _Settings()..failWrites = true;
      await _withCreed(tester, settings: settings);
      await _open(tester);
      expect(
        tester.widget<TextField>(_box).enableIMEPersonalizedLearning,
        isFalse,
      );
      await typeInto(tester, _box, words);
      await tapVisible(tester, _key('save'));
      expect(_message(tester), CreedText.failed);
      settings.failWrites = false;
      await tapVisible(tester, _key('save'));
      expect(
        GoRouter.of(
          tester.element(find.byType(CreedPage)),
        ).state.uri.toString(),
        '/today/creed',
      );
      // Opened to be changed, the box tells the keyboard what it holds:
      // that this is seen shows the recorder can see his words at all.
      await tapVisible(tester, _key('change'));
      await tapVisible(tester, _box);
      await typeInto(tester, _box, changed);
      await tapVisible(tester, _key('save'));
      expect(tester.widget<Text>(_key('words')).data, '“$changed”');
      expect(
        GoRouter.of(
          tester.element(find.byType(CreedPage)),
        ).state.uri.toString(),
        '/today/creed',
      );
      await tapVisible(tester, _key('complete'));
      expect(
        GoRouter.of(
          tester.element(find.byType(TodayPage)),
        ).state.uri.toString(),
        '/today',
      );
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
    expect(carriers, <String>{'flutter/textinput'});
    expect(
      printed,
      containsAll(<String>['heard by debugPrint', 'heard by print']),
    );
    expect(printed.where((line) => line.contains(marker)), isEmpty);
  });

  testWidgets('at twice the text size no word is broken, and a screen reader '
      'hears the sentence and each button', (tester) async {
    final handle = tester.ensureSemantics();
    void expectButtons(List<String> labels) {
      for (final label in labels) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(label: label, isButton: true, hasTapAction: true),
        );
      }
    }

    void expectWhole(String text) {
      final lines = linesOf(tester, find.text(text));
      expect(lines.join(' '), text);
    }

    await _withCreed(tester, textScale: 2);
    await _open(tester);
    expectWhole('“$_creed”');
    expectWhole(CreedText.say);
    expect(find.bySemanticsLabel('“$_creed”'), findsOneWidget);
    expectButtons(<String>[CreedText.complete, CreedText.change]);
    await tapVisible(tester, _key('change'));
    expect(find.byType(FsTextArea), findsOneWidget);
    expectWhole(CreedText.write);
    expectWhole(CreedText.private);
    expect(find.bySemanticsLabel('Your creed'), findsOneWidget);
    expectButtons(<String>[CreedText.save, CreedText.cancel]);
    await tapVisible(tester, _key('cancel'));
    await tapVisible(tester, _key('complete'));
    await _open(tester);
    expectButtons(<String>[CreedText.notDone, CreedText.change]);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
