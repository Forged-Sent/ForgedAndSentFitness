import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/challenges/application/challenge_guide_provider.dart';
import 'package:forged_and_sent/src/features/challenges/data/challenge_guide_loader.dart';
import 'package:forged_and_sent/src/features/challenges/domain/challenge_guide.dart';
import 'package:forged_and_sent/src/features/challenges/presentation/challenge_guide_sheet.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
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

final _link = find.byKey(const ValueKey<String>('fs-challenge-guide'));
final _choose = find.byKey(const ValueKey<String>('fs-choose-week'));

ChallengeGuide _guide() => const ChallengeGuideLoader().fromJson(
  File(ChallengeGuideLoader.asset).readAsStringSync(),
);

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is FsButton && widget.label == label,
);

Future<void> _open(
  WidgetTester tester, {
  ThemeMode theme = ThemeMode.dark,
  Size size = phone,
  double scale = 1,
}) async {
  await pumpApp(tester, themeMode: theme, size: size, textScale: scale);
  await openTab(tester, 'Train');
  // The header alone may fill the viewport at the largest font size.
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
  expect(find.byType(ChallengeGuideSheet), findsOneWidget);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets(
    'Train opens three slots offline with the bundled versions and returns',
    (tester) async {
      await _open(tester);
      expect(
        tab('Walk').hitTestable(),
        findsNothing,
        reason: 'A modal guide covers the other tabs',
      );
      expect(find.text('Watch and Pray'), findsOneWidget);
      expect(find.text('1 Corinthians 16:13'), findsOneWidget);
      expect(find.text('Foundation 50'), findsOneWidget);
      expect(find.text('IRON  ·  50 REPS'), findsOneWidget);
      expect(find.text('25 reps on knees or incline'), findsOneWidget);
      expect(find.text('Mile Time Trial'), findsOneWidget);
      expect(find.text('Bike 3 miles.'), findsOneWidget);
      expect(find.textContaining('points', findRichText: true), findsNothing);
      expect(find.textContaining('proof'), findsNothing);
      expect(find.textContaining('on your honor'), findsNothing);
      expect(_button('Previous week'), findsNothing);
      await tapVisible(tester, _button('Next week'));
      expect(find.text('Pray By Name'), findsOneWidget);
      expect(find.text('Watch and Pray'), findsNothing);
      expect(_choose.hitTestable(), findsOneWidget);
      await tapVisible(tester, _button('Previous week'));
      expect(find.text('Watch and Pray'), findsOneWidget);
      await tapVisible(tester, _button('Back to Train'));
      expect(find.byType(ChallengeGuideSheet), findsNothing);
      expect(find.byType(TrainPage), findsOneWidget);
      expect(_link.hitTestable(), findsOneWidget);
    },
  );

  testWidgets('consulting the guide keeps an open workout through relaunch', (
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
    await tapVisible(tester, _button('Next week'));
    expect(find.text('Burpee 50'), findsOneWidget);
    await tapVisible(tester, _button('Back to Train'));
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

  testWidgets('a failed Train read still lets him consult the bundled guide', (
    tester,
  ) async {
    final store = testStore();
    final workouts = store.workouts as TestWorkoutRepository;
    workouts.failSessionReads = true;
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    expect(find.text('Your plan could not be loaded.'), findsOneWidget);
    expect(_link, findsOneWidget);
    await tapVisible(tester, _link);
    expect(find.text('Watch and Pray'), findsOneWidget);
    await tapVisible(tester, _button('Back to Train'));
    expect(find.text('Your plan could not be loaded.'), findsOneWidget);
    workouts.failSessionReads = false;
    await tapVisible(tester, find.text('TRY AGAIN'));
    expect(trainTodayRow, findsOneWidget);
  });

  testWidgets('all 52 displayed weeks omit scoring and ranking instructions', (
    tester,
  ) async {
    await _open(tester);
    for (final week in _guide().weeks) {
      for (final challenge in week.challenges) {
        expect(find.text(challenge.name), findsOneWidget);
        expect(find.text(challenge.description), findsOneWidget);
      }
      final guideText = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(ChallengeGuideSheet),
              matching: find.byType(Text),
            ),
          )
          .map((node) => node.data ?? '')
          .join(' ');
      expect(
        guideText,
        isNot(
          matches(
            RegExp(
              r'\b(rank(ed|ing|s)?|scor(e|ed|ing|es)|points?|proof|standings?)\b',
              caseSensitive: false,
            ),
          ),
        ),
        reason: 'Week ${week.number}',
      );
      if (week.number < 52) await tapVisible(tester, _button('Next week'));
    }
  });

  testWidgets(
    'return keeps the guide link visible if the plan arrives while reading',
    (tester) async {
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
      expect(find.text('Watch and Pray'), findsOneWidget);
      await tapVisible(tester, _button('Back to Train'));
      expect(trainTodayRow, findsOneWidget);
      expect(_link.hitTestable(), findsOneWidget);
    },
  );

  testWidgets('Back cancels week selection before closing the guide', (
    tester,
  ) async {
    await _open(tester);
    await tapVisible(tester, _button('Next week'));
    await tapVisible(tester, _choose);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Pull-Up 10'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ChallengeGuideSheet), findsNothing);
    expect(_link.hitTestable(), findsOneWidget);
  });

  testWidgets('a held read, failure and explicit retry stay inside the guide', (
    tester,
  ) async {
    var loads = 0;
    final pending = Completer<ChallengeGuide>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          challengeGuideProvider.overrideWith((ref) async {
            if (++loads == 1) return pending.future;
            return _guide();
          }),
        ],
        child: MaterialApp(
          theme: FsTheme.light,
          home: const Scaffold(body: ChallengeGuideSheet()),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Opening the guide…'), findsOneWidget);
    expect(_choose, findsNothing);
    pending.completeError(StateError('internal error details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('internal'), findsNothing);
    expect(find.text('The guide could not be opened.'), findsOneWidget);
    expect(loads, 1);
    await tapVisible(tester, _button('Try again'));
    expect(loads, 2);
    expect(find.text('Foundation 50'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0, 3.12]) {
    testWidgets('choose the final week and revisit it at text scale $scale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await _open(tester, size: const Size(320, 568), scale: scale);
        await tapVisible(tester, _choose);
        final last = find.byKey(const ValueKey<String>('fs-guide-week-52'));
        await tapVisible(tester, last);
        expect(find.text('Gauntlet: Commissioned'), findsOneWidget);
        expect(find.text('Gauntlet: Forged Test'), findsOneWidget);
        expect(find.text('Gauntlet: Year-End Ruck'), findsOneWidget);
        expect(_button('Next week'), findsNothing);
        await tapVisible(tester, _choose);
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.getSemantics(last).label, contains('Week 52'));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapVisible(tester, _button('Previous week'));
        expect(
          find.text(_guide().weeks[50].challenges.first.name),
          findsOneWidget,
        );
        await tapVisible(tester, _button('Back to Train'));
        expect(find.byType(ChallengeGuideSheet), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('weekly challenges in ${mode.name}', (tester) async {
      await _open(tester, theme: mode);
      await loadHeroPhoto(tester);
      expect(find.text('Watch and Pray'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/challenge_guide_${mode.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }
}
