import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/challenges/application/challenge_guide_provider.dart';
import 'package:forged_and_sent/src/features/challenges/data/challenge_guide_loader.dart';
import 'package:forged_and_sent/src/features/challenges/presentation/challenge_guide_sheet.dart';
import 'package:forged_and_sent/src/features/challenges/presentation/challenge_filters.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import '../../support/fs_test_support.dart';

class _DelayedSessions extends TestWorkoutRepository {
  _DelayedSessions(super.days);
  final gate = Completer<void>();

  @override
  Stream<List<WorkoutSession>> watchSessionsOn(String ownerId, LocalDate day) =>
      super.watchSessionsOn(ownerId, day).asyncMap((value) async {
        await gate.future;
        return value;
      });
}

final _openFinder = find.byKey(const ValueKey<String>('fs-find-challenge'));
final _query = find.byKey(const ValueKey<String>('fs-challenge-query'));
final _clear = find.byKey(const ValueKey<String>('fs-clear-guide-query'));
final _cancel = find.byKey(const ValueKey<String>('fs-cancel-guide-query'));
Finder _hit(int week, String slot) =>
    find.byKey(ValueKey<String>('fs-guide-hit-$week-$slot'));
Finder _detail(int week, String slot) =>
    find.byKey(ValueKey<String>('fs-guide-detail-$week-$slot'));

Future<void> _open(
  WidgetTester tester, {
  Size size = phone,
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final guide = const ChallengeGuideLoader().fromJson(
    File(ChallengeGuideLoader.asset).readAsStringSync(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [challengeGuideProvider.overrideWith((ref) async => guide)],
      child: MaterialApp(
        theme: FsTheme.light,
        home: const Scaffold(body: ChallengeGuideSheet()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tapVisible(tester, _openFinder);
}

Future<void> _search(WidgetTester tester, String text) async {
  await tapVisible(tester, _query);
  await tester.enterText(_query, text);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  final type = find.byKey(const ValueKey('fs-guide-type'));
  final gear = find.byKey(const ValueKey('fs-guide-equipment'));
  final reset = find.byKey(const ValueKey('fs-guide-reset'));

  Future<void> choose(WidgetTester tester, Finder control, String label) async {
    await tapVisible(tester, control);
    await tapVisible(tester, find.text(label).last);
  }

  testWidgets('a retained search button cannot stack a second finder', (
    tester,
  ) async {
    await _open(tester);
    final openAgain = tester.widget<FsButton>(_openFinder).onPressed!;
    openAgain();
    await tester.pumpAndSettle();
    expect(_query, findsOneWidget);
    await tapVisible(tester, _cancel);
    expect(_query, findsNothing);
  });

  testWidgets('search sends accessibility focus to the selected title', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final handle = tester.ensureSemantics();
    final events = <dynamic>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (message) async {
        events.add(message);
        return null;
      },
    );
    try {
      await _open(tester);
      await _search(tester, 'endure 3');
      events.clear();
      await tapVisible(tester, _hit(3, 'endure'));
      final title = tester.getSemantics(find.text('Ruck for a Vet'));
      expect(title.label, 'Ruck for a Vet');
      expect(
        events,
        contains(
          allOf(
            containsPair('nodeId', title.id),
            containsPair('type', 'focus'),
          ),
        ),
      );
    } finally {
      messenger.setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility,
        null,
      );
      handle.dispose();
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('search focuses the result and week navigation clears it', (
    tester,
  ) async {
    await _open(tester, scale: 1.3);
    await _search(tester, 'endure 3');
    await tapVisible(tester, _hit(3, 'endure'));
    final title = find.text('Ruck for a Vet');
    expect(title.hitTestable(), findsOneWidget);
    expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);

    final next = find.byWidgetPredicate(
      (widget) => widget is FsButton && widget.label == 'Next week',
    );
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    final caption = find.descendant(of: next, matching: find.byType(Text));
    Focus.of(tester.element(caption)).requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final heading = find.textContaining('WEEK 4 OF 52');
    expect(heading.hitTestable(), findsOneWidget);
    expect(Focus.of(tester.element(heading)).hasPrimaryFocus, isTrue);
    expect(title, findsNothing);
  });

  testWidgets(
    'browse equipment and type together, narrow by week, then read the right card',
    (tester) async {
      await _open(tester);
      await choose(tester, gear, 'Backpack');
      expect(find.text('11 matching challenges'), findsOneWidget);
      await choose(tester, type, 'Endure');
      expect(find.text('10 matching challenges'), findsOneWidget);
      expect(_hit(3, 'endure'), findsOneWidget);
      await _search(tester, 'week 3');
      expect(find.text('1 matching challenge'), findsOneWidget);
      await tapVisible(tester, _hit(3, 'endure'));
      expect(_detail(3, 'endure').hitTestable(), findsOneWidget);
      expect(find.text('Ruck for a Vet'), findsOneWidget);
      await tapVisible(tester, _openFinder);
      expect(reset, findsNothing);
      expect(tester.widget<TextField>(_query).controller!.text, isEmpty);
    },
  );

  testWidgets(
    'reset filters keeps typed words, clear query keeps filters, cancel does not commit',
    (tester) async {
      await _open(tester);
      await _search(tester, 'pray');
      await choose(tester, type, 'Family');
      await choose(tester, gear, 'Backpack');
      expect(find.text('No matching challenges.'), findsOneWidget);
      await tapVisible(tester, reset);
      expect(tester.widget<TextField>(_query).controller!.text, 'pray');
      expect(_hit(1, 'family'), findsOneWidget);
      await choose(tester, gear, 'None');
      await tapVisible(tester, _clear);
      expect(find.text('88 matching challenges'), findsOneWidget);
      await tapVisible(tester, gear);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('88 matching challenges'), findsOneWidget);
      await tapVisible(tester, _cancel);
      await tapVisible(tester, _openFinder);
      expect(reset, findsNothing);
      expect(
        find.text('Search by week, challenge or equipment.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'type and equipment remain usable with a keyboard and large text on a small phone',
    (tester) async {
      await _open(tester, size: const Size(320, 568), scale: 3.12);
      tester.view.viewInsets = const FakeViewPadding(bottom: 236);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await choose(tester, type, 'Iron');
      await choose(tester, gear, 'Backpack');
      expect(find.text('1 matching challenge'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapVisible(tester, reset);
      expect(
        find.text('Search by week, challenge or equipment.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reopening long equipment choices brings keyboard focus on screen',
    (tester) async {
      await _open(tester, size: const Size(320, 568), scale: 3.12);
      await choose(tester, gear, 'Wall');
      expect(find.text('1 matching challenge'), findsOneWidget);
      await tapVisible(tester, gear);
      final selected = find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Wall'),
      );
      expect(selected, findsOneWidget);
      expect(Focus.of(tester.element(selected)).hasFocus, isTrue);
      expect(selected.hitTestable(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Listed equipment'), findsNothing);
      expect(find.text('1 matching challenge'), findsOneWidget);
    },
  );

  testWidgets(
    'keyboard wraps through the equipment list and reveals focused options',
    (tester) async {
      await _open(tester, size: const Size(320, 568), scale: 3.12);
      await tapVisible(tester, gear);
      final tiles = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ListTile),
      );
      final first = tiles.first;
      final last = tiles.last;
      Future<void> backwards() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
      }

      expect(
        Focus.of(tester.element(find.text('All equipment'))).hasFocus,
        isTrue,
      );
      await backwards();
      await backwards();
      expect(
        Focus.of(
          tester.element(
            find.descendant(of: last, matching: find.byType(Text)).first,
          ),
        ).hasFocus,
        isTrue,
      );
      expect(last.hitTestable(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        Focus.of(
          tester.element(
            find.descendant(of: first, matching: find.byType(Text)).first,
          ),
        ).hasFocus,
        isTrue,
      );
      expect(first.hitTestable(), findsOneWidget);
    },
  );

  for (final input in ['result', 'search', 'cancel']) {
    testWidgets(
      'an old $input callback cannot dismiss a filter or a different page',
      (tester) async {
        await _open(tester);
        await _search(tester, 'endure 52');
        final pick = tester.widget<ListTile>(_hit(52, 'endure')).onTap!;
        final submit = tester.widget<TextField>(_query).onSubmitted!;
        final cancel = tester.widget<IconButton>(_cancel).onPressed!;
        final old = switch (input) {
          'result' => pick,
          'search' => () => submit('endure 52'),
          _ => cancel,
        };
        await tapVisible(tester, gear);
        old();
        await tester.pumpAndSettle();
        expect(find.text('Listed equipment'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await _search(tester, 'iron 2');
        if (input != 'cancel') {
          old();
          await tester.pumpAndSettle();
          expect(_hit(2, 'iron'), findsOneWidget);
        }
        await tapVisible(tester, _cancel);
        old();
        await tester.pumpAndSettle();
        expect(find.byType(ChallengeGuideSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'a retained Reset cannot change the filter underneath its chooser',
    (tester) async {
      await _open(tester);
      await choose(tester, type, 'Endure');
      final clearFilters = tester.widget<FsButton>(reset).onPressed!;
      await tapVisible(tester, gear);
      clearFilters();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _search(tester, 'week 3');
      expect(find.text('1 matching challenge'), findsOneWidget);
      expect(_hit(3, 'endure'), findsOneWidget);
      expect(reset, findsOneWidget);
    },
  );

  testWidgets('disposed filters do not forward a retained Reset', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: FsTheme.light,
        home: Scaffold(
          body: ChallengeFilters(
            type: 'Family',
            gear: null,
            equipment: const [],
            onChanged: (_, _) => changes++,
          ),
        ),
      ),
    );
    final retained = tester.widget<FsButton>(reset).onPressed!;
    await tester.pumpWidget(const SizedBox.shrink());
    retained();
    expect(changes, 0);
  });

  for (final action in ['filter', 'option', 'close', 'reset']) {
    testWidgets('a disposed $action action keeps the guide intact', (
      tester,
    ) async {
      await _open(tester);
      await choose(tester, type, 'Family');
      final resetFilters = tester.widget<FsButton>(reset).onPressed!;
      final pick = tester.widget<FsButton>(type).onPressed!;
      await tapVisible(tester, type);
      final option = tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Family'))
          .onTap!;
      final close = tester
          .widget<FsButton>(
            find.byWidgetPredicate(
              (widget) => widget is FsButton && widget.label == 'Cancel',
            ),
          )
          .onPressed!;
      final retained = switch (action) {
        'filter' => pick,
        'option' => option,
        'reset' => resetFilters,
        _ => close,
      };
      close();
      await tester.pumpAndSettle();
      await tapVisible(tester, _cancel);
      retained();
      await tester.pumpAndSettle();
      expect(find.byType(ChallengeGuideSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('finder remains usable while the Train plan is loading', (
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
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-challenge-guide')),
    );
    await tapVisible(tester, _openFinder);
    await _search(tester, 'iron 2');
    expect(_hit(2, 'iron'), findsOneWidget);
    workouts.gate.complete();
    await tester.pumpAndSettle();
    expect(_hit(2, 'iron'), findsOneWidget);
  });

  testWidgets('blank prompt, prefix and cross-field searches', (tester) async {
    await _open(tester);
    expect(
      find.text('Search by week, challenge or equipment.'),
      findsOneWidget,
    );
    expect(_hit(1, 'family'), findsNothing);
    await _search(tester, 'iron found');
    expect(_hit(1, 'iron'), findsOneWidget);
    expect(_hit(1, 'family'), findsNothing);
    await _search(tester, 'pull-up bar');
    expect(_hit(2, 'iron'), findsOneWidget);
    await _search(tester, 'watch pray');
    expect(_hit(1, 'family'), findsOneWidget);
    await _search(tester, 'not-a-challenge-xyz');
    expect(find.text('No matching challenges.'), findsOneWidget);
  });

  testWidgets('number selects exactly week 52 and opens selected detail', (
    tester,
  ) async {
    await _open(tester, size: const Size(320, 568));
    await _search(tester, '52');
    expect(_hit(52, 'family'), findsOneWidget);
    expect(_hit(52, 'iron'), findsOneWidget);
    expect(_hit(52, 'endure'), findsOneWidget);
    expect(_hit(1, 'iron'), findsNothing);
    await tapVisible(tester, _hit(52, 'endure'));
    await tester.pumpAndSettle();
    expect(_query, findsNothing);
    expect(_detail(52, 'endure').hitTestable(), findsOneWidget);
    expect(find.text('Gauntlet: Year-End Ruck'), findsOneWidget);
    final text = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(ChallengeGuideSheet),
            matching: find.byType(Text),
          ),
        )
        .map((e) => e.data ?? '')
        .join(' ');
    expect(
      text,
      isNot(
        matches(
          RegExp(
            r'\b(points?|scor(e|es|ing)|rank(ed|ing)?|proof|standings?)\b',
            caseSensitive: false,
          ),
        ),
      ),
    );
  });

  testWidgets(
    'keyboard submission opens the precise title even with a number',
    (tester) async {
      await _open(tester);
      await _search(tester, 'Foundation 50');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(_query, findsNothing);
      expect(_detail(1, 'iron').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('clear, cancel and reopen do not retain the query', (
    tester,
  ) async {
    await _open(tester);
    await _search(tester, 'foundation');
    expect(find.byTooltip('Clear search'), findsOneWidget);
    expect(find.byTooltip('Cancel search'), findsOneWidget);
    // Keep the way out separate from the control that erases the query.
    expect(
      tester.getRect(_cancel).right,
      lessThanOrEqualTo(tester.getRect(_query).left),
    );
    expect(
      find.descendant(of: _cancel, matching: find.byType(BackButtonIcon)),
      findsOneWidget,
    );
    await tapVisible(tester, _clear);
    expect(tester.widget<TextField>(_query).controller!.text, isEmpty);
    expect(
      find.text('Search by week, challenge or equipment.'),
      findsOneWidget,
    );
    await _search(tester, 'family');
    await tapVisible(tester, _cancel);
    expect(_query, findsNothing);
    await tapVisible(tester, _openFinder);
    expect(tester.widget<TextField>(_query).controller!.text, isEmpty);
    expect(
      find.text('Search by week, challenge or equipment.'),
      findsOneWidget,
    );
  });

  testWidgets('large text with keyboard and Escape keeps the guide usable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await _open(tester, size: const Size(320, 568), scale: 3.12);
      tester.view.viewInsets = const FakeViewPadding(bottom: 236);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await _search(tester, 'iron');
      expect(tester.getBottomLeft(_query).dy, lessThanOrEqualTo(332));
      expect(_clear.hitTestable(), findsOneWidget);
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -380),
      );
      await tester.pumpAndSettle();
      expect(_clear.hitTestable(), findsOneWidget);
      await tester.tap(_clear);
      await tester.pumpAndSettle();
      await _search(tester, 'endure 52');
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.ensureVisible(_hit(52, 'endure'));
      await tester.pumpAndSettle();
      await tapVisible(tester, _hit(52, 'endure'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(_detail(52, 'endure').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapVisible(tester, _openFinder);
      await _search(tester, 'iron');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_query, findsNothing);
      expect(find.byType(ChallengeGuideSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}
