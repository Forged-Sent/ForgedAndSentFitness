import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_scripture.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/challenges/presentation/challenge_guide_sheet.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/workout/data/gym_basics.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/gym_basics_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';

class _CountingBundle extends CachingAssetBundle {
  final evicted = <String>[];
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
  @override
  void evict(String key) {
    evicted.add(key);
    super.evict(key);
  }
}

DevotionalLibrary _withoutJudges() {
  final source =
      jsonDecode(File(DevotionalLibrary.devotionalsAsset).readAsStringSync())
          as Map<String, dynamic>;
  (source['days'] as Map<String, dynamic>).removeWhere(
    (_, day) => (day as Map<String, dynamic>)['ref'] == 'Judges 6:12',
  );
  return DevotionalLibrary.fromJson(
    devotionals: jsonEncode(source),
    esvVerses: File(DevotionalLibrary.esvAsset).readAsStringSync(),
  );
}

class _DelayedSessions extends TestWorkoutRepository {
  _DelayedSessions(super.days);

  final gate = Completer<void>();

  @override
  Stream<List<WorkoutSession>> watchSessionsOn(String ownerId, LocalDate day) =>
      super.watchSessionsOn(ownerId, day).asyncMap((sessions) async {
        await gate.future;
        return sessions;
      });
}

final _link = find.byKey(const ValueKey<String>('fs-gym-basics'));
final _sheet = find.byType(GymBasicsSheet);

DevotionalLibrary _library() => DevotionalLibrary.fromJson(
  devotionals: File(DevotionalLibrary.devotionalsAsset).readAsStringSync(),
  esvVerses: File(DevotionalLibrary.esvAsset).readAsStringSync(),
);

Devotional _judges() =>
    _library().all.firstWhere((day) => day.reference == 'Judges 6:12');

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is FsButton && widget.label == label,
);

FsScripture _verse(WidgetTester tester) =>
    tester.widget<FsScripture>(find.byType(FsScripture));

Future<void> _open(
  WidgetTester tester, {
  ThemeMode theme = ThemeMode.dark,
  Size size = phone,
  double scale = 1,
}) async {
  await pumpApp(tester, themeMode: theme, size: size, textScale: scale);
  await openTab(tester, 'Train');
  await tester.scrollUntilVisible(
    _link,
    240,
    scrollable: find
        .descendant(
          of: find.byType(TrainPage),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tapVisible(tester, _link);
  expect(_sheet, findsOneWidget);
}

void main() {
  setUpAll(loadAppFonts);

  for (final weekly in [false, true]) {
    testWidgets(
      'guide opener stays on the new tab before redraw (weekly $weekly)',
      (tester) async {
        await pumpApp(tester);
        await openTab(tester, 'Train');
        final link = weekly
            ? find.byKey(const ValueKey<String>('fs-challenge-guide'))
            : _link;
        final stale = tester.widget<FsChevronRow>(link).onTap!;
        final shell = tester.widget<StatefulNavigationShell>(
          find.byType(StatefulNavigationShell),
        );
        shell.goBranch(ShellDestinations.all.indexOf(ShellDestinations.today));
        stale();
        await tester.pumpAndSettle();
        expect(find.byType(ChallengeGuideSheet), findsNothing);
        expect(_sheet, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'the beginner paragraphs match the program up to its day-specific rest',
    () {
      final source =
          jsonDecode(File('../seed/workout-themes.json').readAsStringSync())
              as Map<String, dynamic>;
      final notes = source['Forged|1']['notes'] as String;
      final begin = notes.indexOf('New to the gym?');
      final rest = notes.indexOf('Rest 2 to 3 minutes', begin);
      expect(begin, greaterThanOrEqualTo(0));
      expect(rest, greaterThan(begin));
      expect(
        'New to the gym? ${gymBasicsParagraphs.join(' ')}',
        notes.substring(begin, rest).trim(),
      );
    },
  );

  testWidgets('a late dismissal cannot also close the Train route', (
    tester,
  ) async {
    await _open(tester);
    final close = tester.widget<FsButton>(_button('Close')).onPressed!;
    close();
    close();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_link.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    close();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final cover in ['tab', 'root', 'nested', 'disposed']) {
    testWidgets('retained gym opener is inert when $cover', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Train');
      final open = tester.widget<FsChevronRow>(_link).onTap!;
      if (cover == 'tab') {
        await openTab(tester, 'Walk');
      } else if (cover == 'root' || cover == 'nested') {
        unawaited(
          showDialog<void>(
            context: tester.element(_link),
            useRootNavigator: cover == 'root',
            builder: (_) => const AlertDialog(content: Text('Route cover')),
          ),
        );
        await tester.pumpAndSettle();
      } else {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      open();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(tester.takeException(), isNull);
      if (cover == 'root' || cover == 'nested') {
        expect(find.text('Route cover'), findsOneWidget);
      }
    });
  }

  testWidgets('both Train guides share the active root sheet boundary', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Train');
    final link = find.byKey(const ValueKey<String>('fs-challenge-guide'));
    final weekly = tester.widget<FsChevronRow>(link).onTap!;
    final gym = tester.widget<FsChevronRow>(_link).onTap!;
    gym();
    weekly();
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    expect(find.byType(ChallengeGuideSheet), findsNothing);
    await tapVisible(tester, _button('Close'));
    weekly();
    weekly();
    gym();
    await tester.pumpAndSettle();
    expect(find.byType(ChallengeGuideSheet), findsOneWidget);
    expect(_sheet, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ChallengeGuideSheet), findsNothing);
    await openTab(tester, 'Walk');
    weekly();
    await tester.pumpAndSettle();
    expect(find.byType(ChallengeGuideSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rapid retained gym opener taps open only one sheet', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Train');
    final open = tester.widget<FsChevronRow>(_link).onTap!;
    open();
    open();
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    await tapVisible(tester, _button('Close'));
    expect(_sheet, findsNothing);
    expect(tester.takeException(), isNull);
    await tapVisible(tester, _link);
    expect(_sheet, findsOneWidget);
  });

  for (final missing in [false, true]) {
    testWidgets(
      'stale verse retry is inert after recovery (missing: $missing)',
      (tester) async {
        var loads = 0;
        final bundle = _CountingBundle();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              assetBundleProvider.overrideWithValue(bundle),
              devotionalLibraryProvider.overrideWith((ref) async {
                if (++loads == 1) {
                  if (missing) return _withoutJudges();
                  throw StateError('read failed');
                }
                return _library();
              }),
            ],
            child: MaterialApp(
              theme: FsTheme.light,
              home: const Scaffold(body: GymBasicsSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final retry = tester.widget<FsButton>(_button('Try again')).onPressed!;
        retry();
        await tester.pumpAndSettle();
        expect(loads, 2);
        expect(_verse(tester).reference, 'Judges 6:12');
        expect(bundle.evicted, hasLength(2));
        retry();
        await tester.pumpAndSettle();
        expect(loads, 2);
        expect(bundle.evicted, hasLength(2));
        expect(_verse(tester).reference, 'Judges 6:12');
      },
    );
  }

  testWidgets(
    'a retry retained from an older failure cannot retry a new failure',
    (tester) async {
      var loads = 0;
      final bundle = _CountingBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            assetBundleProvider.overrideWithValue(bundle),
            devotionalLibraryProvider.overrideWith((ref) async {
              if (++loads <= 2) throw StateError('failure $loads');
              return _library();
            }),
          ],
          child: MaterialApp(
            theme: FsTheme.light,
            home: const Scaffold(body: GymBasicsSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final stale = tester.widget<FsButton>(_button('Try again')).onPressed!;
      stale();
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(bundle.evicted, hasLength(2));
      stale();
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(bundle.evicted, hasLength(2));
      await tapVisible(tester, _button('Try again'));
      expect(loads, 3);
      expect(bundle.evicted, hasLength(4));
      expect(_verse(tester).reference, 'Judges 6:12');
    },
  );

  testWidgets('the guide reopens after retry recovers the verse', (
    tester,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devotionalLibraryProvider.overrideWith((ref) async {
            if (++loads == 1) throw StateError('first load failed');
            return _library();
          }),
        ],
        child: MaterialApp(
          theme: FsTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showGymBasics(context),
                child: const Text('Open guide'),
              ),
            ),
          ),
        ),
      ),
    );
    await tapVisible(tester, find.text('Open guide'));
    await tapVisible(tester, _button('Try again'));
    expect(_verse(tester).reference, 'Judges 6:12');
    await tapVisible(tester, _button('Close'));
    expect(_sheet, findsNothing);
    await tapVisible(tester, find.text('Open guide'));
    expect(_verse(tester).reference, 'Judges 6:12');
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('beginner guide appearance in ${mode.name}', (tester) async {
      await _open(tester, theme: mode);
      await loadHeroPhoto(tester);
      expect(_verse(tester).reference, 'Judges 6:12');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/gym_basics_${mode.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }

  testWidgets('Train opens the notes in order with the coach and verse', (
    tester,
  ) async {
    await _open(tester);
    expect(tab('Walk').hitTestable(), findsNothing);
    expect(find.text('Coach Gideon'), findsOneWidget);
    var previous = double.negativeInfinity;
    for (final paragraph in gymBasicsParagraphs) {
      final text = find.text(paragraph);
      expect(text, findsOneWidget);
      final top = tester.getTopLeft(text).dy;
      expect(top, greaterThan(previous));
      previous = top;
    }
    expect(_verse(tester).text, _judges().bsbText);
    expect(_verse(tester).reference, 'Judges 6:12');
    expect(_verse(tester).translation, 'BSB');
    expect(find.text(ScriptureNotices.bsb), findsOneWidget);
  });

  testWidgets('ESV shows its notice and the next opening is BSB again', (
    tester,
  ) async {
    await _open(tester);
    await tapVisible(tester, _button('ESV'));
    final esv = _judges().esvText;
    if (esv == null) {
      expect(find.text(ScriptureNotices.esvLimitReached), findsOneWidget);
      expect(find.text(ScriptureNotices.esv), findsNothing);
    } else {
      expect(_verse(tester).text, esv);
      expect(_verse(tester).translation, 'ESV');
      expect(find.text(ScriptureNotices.esv), findsOneWidget);
    }
    await tapVisible(tester, _button('Close'));
    await tapVisible(tester, _link);
    expect(_verse(tester).translation, 'BSB');
    expect(find.text(ScriptureNotices.bsb), findsOneWidget);
    expect(find.text(ScriptureNotices.esv), findsNothing);
  });

  testWidgets('Close, Got it and system Back each return to Train', (
    tester,
  ) async {
    await _open(tester);
    for (final label in ['Close', 'Got it']) {
      await tapVisible(tester, _button(label));
      expect(_sheet, findsNothing);
      expect(_link.hitTestable(), findsOneWidget);
      await tapVisible(tester, _link);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_link.hitTestable(), findsOneWidget);
  });

  testWidgets('the keyboard opens and closes it and focus returns', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Train');
    await tester.ensureVisible(_link);
    await tester.pumpAndSettle();
    final opener = Focus.of(
      tester.element(find.text('New to the gym? Start here')),
    );
    opener.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(opener.hasPrimaryFocus, isTrue);
    expect(_link.hitTestable(), findsOneWidget);
  });

  testWidgets('a wider window while reading still returns to the link', (
    tester,
  ) async {
    await _open(tester);
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    await tapVisible(tester, _button('Got it'));
    expect(_sheet, findsNothing);
    expect(_link.hitTestable(), findsOneWidget);
  });

  testWidgets('the link stays in view if the plan arrives while reading', (
    tester,
  ) async {
    final days = TestDayRepository();
    final original = testStore(days: days);
    final workouts = _DelayedSessions(days);
    final store = LocalStore(
      ownerId: original.ownerId,
      days: days,
      journal: original.journal,
      settings: original.settings,
      workouts: workouts,
      close: original.close,
    );
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    expect(trainTodayRow, findsNothing);
    await tapVisible(tester, _link);
    workouts.gate.complete();
    await tester.pumpAndSettle();
    await tapVisible(tester, _button('Got it'));
    expect(trainTodayRow, findsOneWidget);
    expect(_link.hitTestable(), findsOneWidget);
  });

  testWidgets('a failed Train read still lets him open the notes', (
    tester,
  ) async {
    final store = testStore();
    final workouts = store.workouts as TestWorkoutRepository;
    workouts.failSessionReads = true;
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    expect(find.text('Your plan could not be loaded.'), findsOneWidget);
    await tapVisible(tester, _link);
    expect(find.text(gymBasicsParagraphs.first), findsOneWidget);
    await tapVisible(tester, _button('Close'));
    expect(find.text('Your plan could not be loaded.'), findsOneWidget);
  });

  testWidgets('reading the notes leaves an open workout as it was', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await typeNumber(tester, repsField(0, 0), '8');
    await typeNumber(tester, weightField(0, 0), '45');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('‹ BACK'));
    await tapVisible(tester, _link);
    await tapVisible(tester, _button('Got it'));
    await relaunchApp(tester, app);
    await openTodaysWorkout(tester);
    String value(Finder field) => tester
        .widget<EditableText>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        )
        .controller
        .text;
    await showOnWorkoutPage(tester, repsField(0, 0));
    expect(value(repsField(0, 0)), '8');
    expect(value(weightField(0, 0)), '45');
  });

  testWidgets('a failed verse read keeps the notes and can be retried', (
    tester,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devotionalLibraryProvider.overrideWith((ref) async {
            if (++loads == 1) throw StateError('internal error details');
            return _library();
          }),
        ],
        child: MaterialApp(
          theme: FsTheme.light,
          home: const Scaffold(body: GymBasicsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The verse could not be opened.'), findsOneWidget);
    expect(find.textContaining('internal'), findsNothing);
    for (final paragraph in gymBasicsParagraphs) {
      expect(find.text(paragraph), findsOneWidget);
    }
    await tapVisible(tester, _button('Try again'));
    expect(loads, 2);
    expect(_verse(tester).reference, 'Judges 6:12');
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    for (final scale in [2.0, 3.12]) {
      testWidgets('fits 320px in ${mode.name} at text scale $scale', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        try {
          await _open(
            tester,
            theme: mode,
            size: const Size(320, 568),
            scale: scale,
          );
          expect(tester.getSemantics(_button('Close')).label, 'Close');
          expect(find.bySemanticsLabel('G'), findsNothing);
          await tapVisible(tester, _button('ESV'));
          await tester.ensureVisible(find.text(gymBasicsParagraphs.last));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tapVisible(tester, _button('Got it'));
          expect(_sheet, findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      });
    }
  }
}
