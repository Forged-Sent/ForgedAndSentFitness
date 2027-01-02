import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_scripture.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/workout/data/gym_basics.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/gym_basics_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';

import '../../support/fs_test_support.dart';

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
