import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_card_catalog_provider.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_card_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show WorkoutKey;
import 'package:forged_and_sent/src/features/workout/presentation/workout_card_image.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/application/workout_card.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/personal_record.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart'
    show
        TestWorkoutRepository,
        loadAppFonts,
        loadBundledWorkoutLibrary,
        openTab,
        pumpApp,
        testStore;
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession, ownerA, ownerB;

const _day = LocalDate(2026, 11, 9);
const _title = 'Private workout title';
const _privateExercise = 'Private rehab appointment';

WorkoutSession _session(
  List<SessionExercise> exercises, {
  String owner = ownerA,
  String program = WorkoutLibrary.program,
  String sessionType = 'Core',
  int planDay = 1,
  int planWeek = 1,
  bool finished = true,
}) => WorkoutSession(
  id: 'private-session-id',
  ownerId: owner,
  day: _day,
  program: program,
  planDay: planDay,
  planWeek: planWeek,
  title: _title,
  sessionType: sessionType,
  minutes: 80,
  startedAtUtc: DateTime.utc(2026, 11, 10, 6, 45),
  startUtcOffset: const Duration(hours: -7),
  finishedAtUtc: finished ? DateTime.utc(2026, 11, 10, 7, 15) : null,
  finishUtcOffset: const Duration(hours: -7),
  finishEventId: 'private-completion-id',
  refusalReason: 'Private refusal detail',
  exercises: exercises,
);

SessionSet _set(
  int position, {
  int? amount,
  double? weight,
  bool warmUp = false,
  bool ticked = false,
}) => SessionSet(
  id: 'private-set-$position',
  position: position,
  target: 'Private prescription target',
  reps: amount,
  weightLb: weight,
  kind: warmUp ? SetKind.warmUp : SetKind.working,
  ticked: ticked,
);

SessionExercise _exercise(
  String id,
  String movement,
  List<SessionSet> sets, {
  String name = _privateExercise,
  SetMeasure measure = SetMeasure.reps,
  WeightMode weightMode = WeightMode.required,
}) => SessionExercise(
  id: id,
  position: 0,
  movementId: movement,
  name: name,
  prescription: 'Private prescription',
  measure: measure,
  weightMode: weightMode,
  restBaseSeconds: 120,
  sets: sets,
);

typedef _Row = ({
  SetMeasure measure,
  int? amount,
  double? load,
  bool warmUp,
  bool added,
});

_Row _row(WorkoutCardSet set) => (
  measure: set.measure,
  amount: set.amount,
  load: set.weightLb,
  warmUp: set.isWarmUp,
  added: set.addedWeight,
);

void main() {
  late WorkoutLibrary library;
  late WorkoutCardCatalog catalog;

  setUpAll(() async {
    await loadAppFonts();
    library = loadBundledWorkoutLibrary();
    catalog = WorkoutCardCatalog.fromJson(
      File(WorkoutLibrary.movementsAsset).readAsStringSync(),
    );
  });

  WorkoutCard? project(
    WorkoutSession? session, {
    Map<String, PersonalRecord> records = const {},
    bool useLibrary = true,
    bool useCatalog = true,
  }) => projectWorkoutCard(
    session,
    ownerId: ownerA,
    library: useLibrary ? library : null,
    catalog: useCatalog ? catalog : null,
    records: records,
  );

  testWidgets(
    'all counted sets are readable in order with no private labels at large scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      WorkoutCard reload() => project(
        _session(
          [
            for (var i = 0; i < 4; i++)
              _exercise('private-$i', 'own:secret-$i', [
                for (var s = 0; s < 10; s++)
                  _set(s, amount: i * 10 + s + 1, weight: 85, warmUp: s == 0),
                _set(10, weight: 999),
              ]),
          ],
          program: 'Member workout',
          sessionType: 'Member workout',
          planDay: 0,
          planWeek: 0,
        ),
      )!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkoutCardImage(card: reload())),
        ),
      );
      final image = find.byKey(const ValueKey('fs-card-image'));
      final read = find.ancestor(
        of: image,
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.image == true,
        ),
      );
      final labels = <String>[];
      for (var i = 0; i < 40; i++) {
        final text = tester.widget<Semantics>(read).properties.label!;
        expect(text, contains('MY OWN WORKOUT'));
        expect(text, contains('Another exercise'));
        expect(text, isNot(contains('Private')));
        expect(text, isNot(contains('secret')));
        expect(text, isNot(contains('999')));
        labels.add(text);
        final next = find.byTooltip('Next page');
        if (tester
                .widget<IconButton>(
                  find.ancestor(of: next, matching: find.byType(IconButton)),
                )
                .onPressed ==
            null) {
          break;
        }
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      expect(labels.length, greaterThan(1));
      tester.widget<Slider>(find.byType(Slider)).onChanged!(2);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
      // The owner emitted a new instance of the same finished snapshot.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkoutCardImage(card: reload())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Semantics>(read).properties.label, labels.last);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
      final words = labels.join('\n');
      expect(RegExp('Warm-up').allMatches(words).length, 4);
      expect(
        RegExp(
          r'(\d+) reps? × 85 lb',
        ).allMatches(words).map((m) => int.parse(m[1]!)),
        List.generate(40, (i) => i + 1),
      );
      await tester.tap(find.byTooltip('Previous page'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Semantics>(read).properties.label,
        labels[labels.length - 2],
      );
      expect(tester.takeException(), isNull);
    },
  );

  Future<ProviderContainer> openMultiLiftCard(
    WidgetTester tester,
    Future<WorkoutCardCatalog> Function() readCatalog,
  ) async {
    final store = testStore();
    final workouts = store.workouts;
    await tester.runAsync(() async {
      final start = DateTime(2026, 11, 9, 18);
      await workouts.seedSession(
        newSession(
          'chosen',
          start,
          owner: store.ownerId,
          exercises: [
            for (var i = 0; i < 7; i++)
              exercise('lift-$i', position: i, movementId: 'Back Squat'),
          ],
        ),
      );
      for (var i = 0; i < 7; i++) {
        for (var j = 0; j < 3; j++) {
          await workouts.setReps('lift-$i-s$j', i + 1);
          await workouts.setWeight('lift-$i-s$j', 105);
        }
      }
      await workouts.finishSession(
        'chosen',
        start.add(const Duration(minutes: 28)),
      );
    });
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        workoutLibraryProvider.overrideWith((ref) async => library),
        workoutCardCatalogProvider.overrideWith((ref) => readCatalog()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FsTheme.light,
          home: Scaffold(
            body: WorkoutCardButton(
              workout: const WorkoutKey(_day, 'chosen'),
              ownerId: store.ownerId,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('fs-view-workout-card')));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets(
    'card keyboard traversal keeps lift choices in view across both wraps',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openMultiLiftCard(tester, () async => catalog);

      void expectFocus(Finder control) {
        final target = FocusManager.instance.primaryFocus?.context;
        expect(
          find.descendant(
            of: control,
            matching: find.byElementPredicate((e) => identical(e, target)),
            matchRoot: true,
          ),
          findsOneWidget,
          reason: 'Expected keyboard focus inside $control',
        );
        expect(control.hitTestable(), findsOneWidget);
      }

      Future<void> tab(Finder control, {bool reverse = false}) async {
        if (reverse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (reverse) {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.pumpAndSettle();
        expectFocus(control);
      }

      final close = find.byType(CloseButton);
      final back = find.widgetWithText(TextButton, 'Back to card');
      final lifts = [
        for (var i = 1; i <= 7; i++)
          find.ancestor(
            of: find.textContaining('$i. Barbell Back Squat'),
            matching: find.byType(TextButton),
          ),
      ];
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      await tab(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tab(find.byType(TextButton));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expectFocus(lifts.first);
      await tab(close, reverse: true);
      await tab(back, reverse: true);
      for (final lift in lifts.reversed) {
        await tab(lift, reverse: true);
      }
      for (final lift in lifts.skip(1)) {
        await tab(lift);
      }
      await tab(back);
      await tab(close);
      await tab(lifts.first);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1.5);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tab(find.byType(TextButton));
      await tab(find.widgetWithIcon(IconButton, Icons.chevron_right));
      await tab(find.byType(Slider));
      await tab(find.widgetWithIcon(IconButton, Icons.zoom_out_map));
      await tab(close);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets(
    'card zoom keeps the panned centre for keyboard and slider adjustments',
    (tester) async {
      await openMultiLiftCard(tester, () async => catalog);
      final viewer = find.byType(InteractiveViewer);
      final controller = tester
          .widget<InteractiveViewer>(viewer)
          .transformationController!;
      final center = tester.getSize(viewer).center(Offset.zero);
      final slider = find.byType(Slider);
      tester.widget<Slider>(slider).onChanged!(3);
      await tester.pumpAndSettle();
      await tester.timedDrag(
        viewer,
        const Offset(46, 38),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      final point = controller.toScene(center);
      expect(point.dx, lessThan(center.dx));
      expect(point.dy, lessThan(center.dy));
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 3.5);
      expect(controller.toScene(center), offsetMoreOrLessEquals(point));
      tester.widget<Slider>(slider).onChanged!(2.5);
      await tester.pumpAndSettle();
      expect(controller.toScene(center), offsetMoreOrLessEquals(point));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
      await tester.pumpAndSettle();
      expect(controller.value, Matrix4.identity());
    },
  );

  for (final size in [const Size(800, 280), const Size(390, 844)]) {
    testWidgets(
      'card touch bounds keep a drag and fling on the image at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        await openMultiLiftCard(tester, () async => catalog);
        final viewer = find.byType(InteractiveViewer);
        final image = find.byKey(const ValueKey('fs-card-image'));
        final slider = find.byType(Slider);
        final bounds = tester.getRect(viewer);
        final original = tester.getRect(image);
        tester.widget<Slider>(slider).onChanged!(4);
        await tester.pumpAndSettle();

        void expectVisible() {
          final painted = tester.getRect(image);
          expect(
            painted.overlaps(bounds),
            isTrue,
            reason: '$painted vs $bounds',
          );
          if (painted.width < bounds.width) {
            expect(painted.center.dx, closeTo(bounds.center.dx, 0.01));
          } else {
            expect(painted.left, lessThanOrEqualTo(bounds.left + 0.01));
            expect(painted.right, greaterThanOrEqualTo(bounds.right - 0.01));
          }
          if (painted.height < bounds.height) {
            expect(painted.center.dy, closeTo(bounds.center.dy, 0.01));
          } else {
            expect(painted.top, lessThanOrEqualTo(bounds.top + 0.01));
            expect(painted.bottom, greaterThanOrEqualTo(bounds.bottom - 0.01));
          }
        }

        // Swipe repeatedly toward the letterbox margin.
        final swipe = size.width > size.height
            ? const Offset(310, 0)
            : const Offset(0, 290);
        for (var i = 0; i < 4; i++) {
          await tester.timedDrag(
            viewer,
            swipe,
            const Duration(milliseconds: 750),
          );
          await tester.pumpAndSettle();
        }
        expectVisible();
        for (final delta in [-swipe, swipe]) {
          await tester.fling(viewer, delta, 7000);
          await tester.pump(const Duration(milliseconds: 150));
          expectVisible();
          await tester.pumpAndSettle();
          expectVisible();
        }
        expect(tester.widget<Slider>(slider).value, 4);
        await tester.tap(find.byTooltip('Reset zoom'));
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(slider).value, 1);
        expect(tester.getRect(image), original);
      },
    );
  }

  testWidgets('card touch bounds keep a pinch on the card and zoom back out', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 280);
    addTearDown(tester.view.reset);
    await openMultiLiftCard(tester, () async => catalog);
    final viewer = find.byType(InteractiveViewer);
    final image = find.byKey(const ValueKey('fs-card-image'));
    final slider = find.byType(Slider);
    final center = tester.getCenter(viewer);
    final original = tester.getRect(image);
    Future<void> pinch(double start, double end) async {
      final a = await tester.startGesture(center - Offset(start, 0));
      final b = await tester.startGesture(center + Offset(start, 0));
      for (var i = 1; i <= 8; i++) {
        final distance = Offset(start + (end - start) * i / 8, 0);
        await a.moveTo(center - distance);
        await b.moveTo(center + distance);
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.getCenter(image).dx, closeTo(center.dx, 0.01));
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
    }

    await pinch(12, 180);
    expect(tester.widget<Slider>(slider).value, closeTo(4, 0.01));
    await pinch(180, 12);
    expect(tester.widget<Slider>(slider).value, closeTo(1, 0.01));
    expect(tester.getRect(image), original);
  });

  for (final (adjustment, signal) in [
    ('keyboard', null),
    (null, PointerDeviceKind.mouse),
    ('keyboard', PointerDeviceKind.mouse),
    ('slider', PointerDeviceKind.mouse),
    (null, PointerDeviceKind.trackpad),
  ]) {
    final controls = [
      adjustment,
      signal?.name,
    ].whereType<String>().join(' then ');
    testWidgets('card touch bounds stop inertia on $controls input', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await openMultiLiftCard(tester, () async => catalog);
      final viewer = find.byType(InteractiveViewer);
      final image = find.byKey(const ValueKey('fs-card-image'));
      final slider = find.byType(Slider);
      tester.widget<Slider>(slider).onChanged!(4);
      await tester.pumpAndSettle();
      await tester.fling(viewer, const Offset(-140, 0), 3400);
      await tester.pump(const Duration(milliseconds: 16));
      if (adjustment == 'keyboard') {
        await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      } else if (adjustment == 'slider') {
        tester.widget<Slider>(slider).onChanged!(3.5);
      }
      await tester.pump();
      final initial = adjustment == null ? 4.0 : 3.5;
      expect(tester.widget<Slider>(slider).value, initial);
      if (signal != null) {
        final before = tester.getCenter(image);
        await tester.sendEventToBinding(
          PointerScrollEvent(
            kind: signal,
            position: tester.getCenter(viewer),
            scrollDelta: const Offset(0, 25),
          ),
        );
        await tester.pump();
        if (signal == PointerDeviceKind.mouse) {
          expect(tester.widget<Slider>(slider).value, lessThan(initial));
        } else {
          expect(tester.getCenter(image).dy, lessThan(before.dy));
        }
      }
      final adjusted = tester.getCenter(image);
      final zoom = tester.widget<Slider>(slider).value;
      await tester.pumpAndSettle();
      expect(tester.getCenter(image), offsetMoreOrLessEquals(adjusted));
      expect(tester.widget<Slider>(slider).value, zoom);
      await tester.drag(viewer, const Offset(110, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(image).dx, greaterThan(adjusted.dx));
    });
  }

  Future<void> pan(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    int times = 8,
  }) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    try {
      for (var i = 0; i < times; i++) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }
    } finally {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'card resize keeps a zoomed edge visible through rotation and page changes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await openMultiLiftCard(tester, () async => catalog);
      final viewer = find.byType(InteractiveViewer);
      final image = find.byKey(const ValueKey('fs-card-image'));
      final slider = find.byType(Slider);
      tester.widget<Slider>(slider).onChanged!(4);
      await tester.pumpAndSettle();
      await pan(tester, LogicalKeyboardKey.arrowDown);
      final before = tester.getRect(image);
      final viewport = tester.getRect(viewer);
      expect(before.bottom, closeTo(viewport.bottom, 0.01));
      final fraction = (viewport.center.dy - before.top) / before.height;

      tester.view.physicalSize = const Size(844, 390);
      await tester.pump();
      expect(tester.getRect(image).overlaps(tester.getRect(viewer)), isTrue);
      await tester.pumpAndSettle();
      final rotated = tester.getRect(image);
      final visible = tester.getRect(viewer);
      expect(
        (visible.center.dy - rotated.top) / rotated.height,
        closeTo(fraction, 0.001),
      );
      expect(rotated.center.dx, closeTo(visible.center.dx, 0.01));
      expect(tester.widget<Slider>(slider).value, 4);
      await pan(tester, LogicalKeyboardKey.arrowDown);
      expect(tester.getRect(image).bottom, closeTo(visible.bottom, 0.01));
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(tester.getRect(image).bottom, closeTo(viewport.bottom, 0.01));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Page 2 of')), findsOneWidget);
      expect(tester.widget<Slider>(slider).value, 1);
      expect(
        tester.getRect(image).center,
        offsetMoreOrLessEquals(viewport.center),
      );
    },
  );

  testWidgets(
    'card resize behind the lift picker preserves the same point on return',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await openMultiLiftCard(tester, () async => catalog);
      final viewer = find.byType(InteractiveViewer);
      final image = find.byKey(const ValueKey('fs-card-image'));
      final slider = find.byType(Slider);
      Offset relativeCenter() {
        final painted = tester.getRect(image);
        final point = tester.getCenter(viewer) - painted.topLeft;
        return Offset(point.dx / painted.width, point.dy / painted.height);
      }

      tester.widget<Slider>(slider).onChanged!(4);
      await tester.pumpAndSettle();
      await pan(tester, LogicalKeyboardKey.arrowLeft, times: 1);
      await pan(tester, LogicalKeyboardKey.arrowUp, times: 1);
      final point = relativeCenter();
      expect(point.dx, lessThan(0.5));
      expect(point.dy, lessThan(0.5));
      await tester.tap(find.byTooltip('Jump to lift'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(520, 710);
      await tester.pumpAndSettle();
      expect(image, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(relativeCenter(), offsetMoreOrLessEquals(point));
      expect(tester.widget<Slider>(slider).value, 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 3.5);
      expect(relativeCenter(), offsetMoreOrLessEquals(point));
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'card keyboard panning reaches every edge and plain arrows still page',
    (tester) async {
      await openMultiLiftCard(tester, () async => catalog);
      final viewer = find.byType(InteractiveViewer);
      final image = find.byKey(const ValueKey('fs-card-image'));
      final slider = find.byType(Slider);
      final bounds = tester.getRect(viewer);
      expect(
        find.byTooltip('Pan when zoomed with Shift + arrow keys'),
        findsOneWidget,
      );
      tester.widget<Slider>(slider).onChanged!(4);
      await tester.pumpAndSettle();
      expect(tester.getRect(image).left, lessThan(bounds.left));
      await pan(tester, LogicalKeyboardKey.arrowLeft);
      await pan(tester, LogicalKeyboardKey.arrowUp);
      expect(
        tester.getRect(image).topLeft,
        offsetMoreOrLessEquals(bounds.topLeft),
      );
      await pan(tester, LogicalKeyboardKey.arrowRight);
      await pan(tester, LogicalKeyboardKey.arrowDown);
      expect(
        tester.getRect(image).bottomRight,
        offsetMoreOrLessEquals(bounds.bottomRight),
      );
      expect(tester.widget<Slider>(slider).value, 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Page 2 of')), findsOneWidget);
      expect(tester.widget<Slider>(slider).value, 1);
      expect(
        tester.getRect(image).center,
        offsetMoreOrLessEquals(bounds.center),
      );
    },
  );

  testWidgets(
    'hold a card refresh on page two without revealing old pixels or losing zoom',
    (tester) async {
      final waiting = Completer<WorkoutCardCatalog>();
      var delayed = false;
      final container = await openMultiLiftCard(
        tester,
        () async => delayed ? await waiting.future : catalog,
      );
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(2);
      await tester.pumpAndSettle();
      final second = find.bySemanticsLabel(RegExp('Page 2 of'));
      expect(second, findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
      delayed = true;
      container.invalidate(workoutCardCatalogProvider);
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const ValueKey('fs-card-image')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Back Squat')), findsNothing);
      waiting.complete(catalog);
      await tester.pumpAndSettle();
      expect(second, findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
      await tester.tap(find.byTooltip('Jump to lift'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7. Barbell Back Squat'), findsOneWidget);
      final close = find.byType(CloseButton);
      final oldClose = tester.widget<CloseButton>(close).onPressed!;
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);

      await tester.tap(find.byKey(const ValueKey('fs-view-workout-card')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Jump to lift'));
      oldClose();
      await tester.pumpAndSettle();
      expect(find.textContaining('7. Barbell Back Squat'), findsOneWidget);

      // An open list of lifts must not outlive the store it was read from.
      container.updateOverrides([
        localStoreProvider.overrideWithValue(testStore()),
        workoutLibraryProvider.overrideWith((ref) async => library),
        workoutCardCatalogProvider.overrideWith((ref) async => catalog),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Jump to lift'), findsNothing);
      expect(find.textContaining('Barbell Back Squat'), findsNothing);
      expect(find.text('This workout is no longer available.'), findsOneWidget);
    },
  );

  testWidgets('jump to the start of any lift, with duplicates and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final card = project(
      _session([
        for (final (i, (movement, count)) in [
          ('Back Squat', 3),
          ('own:secret-a', 30),
          ('own:secret-b', 3),
          ('Back Squat', 3),
        ].indexed)
          _exercise('private-$i', movement, [
            for (var s = 0; s < count; s++)
              _set(s, amount: (i + 1) * 100 + s + 1, weight: 85),
          ]),
      ]),
    )!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WorkoutCardImage(card: card)),
      ),
    );
    final read = find.ancestor(
      of: find.byKey(const ValueKey('fs-card-image')),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.image == true,
      ),
    );
    final pages = <int>[];
    // Last first, so jumps go both forwards and backwards.
    for (final (i, name) in [
      (3, 'Barbell Back Squat'),
      (0, 'Barbell Back Squat'),
      (2, 'Another exercise'),
      (1, 'Another exercise'),
    ]) {
      tester.widget<Slider>(find.byType(Slider)).onChanged!(2);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Jump to lift'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Private'), findsNothing);
      expect(find.textContaining('secret'), findsNothing);
      final entry = find.textContaining('${i + 1}. $name · Page ');
      expect(entry, findsOneWidget);
      final page = int.parse(
        tester.widget<Text>(entry).data!.split('Page ').last,
      );
      pages.add(page);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('Jump to lift'), findsNothing);
      expect(find.textContaining(RegExp('^$page / ')), findsOneWidget);
      expect(
        tester.widget<Semantics>(read).properties.label,
        contains('$name\n${(i + 1) * 100 + 1} reps × 85 lb'),
      );
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
      expect(tester.takeException(), isNull);
    }
    // The second lift spans pages, so the third starts after its start.
    expect(pages[2], greaterThan(pages[3]));
  });

  testWidgets('the list of lifts works from the keyboard', (tester) async {
    final card = project(
      _session([
        _exercise('l1', 'Back Squat', [
          for (var s = 0; s < 30; s++) _set(s, amount: s + 1, weight: 85),
        ]),
      ]),
    )!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WorkoutCardImage(card: card)),
      ),
    );
    await tester.pumpAndSettle();
    final first = find.textContaining(RegExp(r'^1 / '));
    final second = find.textContaining(RegExp(r'^2 / '));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(second, findsOneWidget);
    await tester.tap(find.byTooltip('Jump to lift'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Jump to lift'), findsNothing);
    expect(second, findsOneWidget);
    await tester.tap(find.byTooltip('Jump to lift'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(second, findsOneWidget);
  });

  testWidgets('recoloring a refreshed card keeps its page, zoom and picker', (
    tester,
  ) async {
    WorkoutCard card() => project(
      _session([
        _exercise('l1', 'Back Squat', [
          for (var s = 0; s < 30; s++) _set(s, amount: s + 1, weight: 85),
        ]),
      ]),
    )!;
    Future<void> show(ThemeMode mode) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: FsTheme.light,
          darkTheme: FsTheme.dark,
          themeMode: mode,
          themeAnimationDuration: Duration.zero,
          home: Scaffold(body: WorkoutCardImage(card: card())),
        ),
      );
      await tester.pumpAndSettle();
    }

    final second = find.bySemanticsLabel(RegExp('Page 2 of'));
    final slider = find.byType(Slider);
    await show(ThemeMode.dark);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    tester.widget<Slider>(slider).onChanged!(2);
    await tester.pumpAndSettle();

    await show(ThemeMode.light);
    expect(second, findsOneWidget);
    expect(tester.widget<Slider>(slider).value, 2);
    await tester.tap(find.byTooltip('Jump to lift'));
    await tester.pumpAndSettle();

    await show(ThemeMode.dark);
    expect(find.text('Jump to lift'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(second, findsOneWidget);
    expect(tester.widget<Slider>(slider).value, 2);
  });

  testWidgets('system Back closes the lift picker before the card route', (
    tester,
  ) async {
    final card = project(
      _session([
        _exercise('l1', 'Back Squat', [
          for (var s = 0; s < 30; s++) _set(s, amount: s + 1, weight: 85),
        ]),
      ]),
    )!;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Workout summary')),
      ),
    );
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute(
          builder: (_) => Scaffold(body: WorkoutCardImage(card: card)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider)).onChanged!(2);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Jump to lift'));
    await tester.pumpAndSettle();
    expect(find.text('Jump to lift'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Jump to lift'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Page 2 of')), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 2);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutCardImage), findsNothing);
    expect(find.text('Workout summary'), findsOneWidget);
  });

  testWidgets('an old list of lifts retires when its card does', (
    tester,
  ) async {
    WorkoutCard card(String movement) => project(
      _session([
        _exercise('l1', movement, [
          for (var s = 0; s < 30; s++) _set(s, amount: s + 1, weight: 85),
        ]),
      ]),
    )!;
    Future<void> show(Widget image) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: image)));
      await tester.pump();
    }

    final entry = find.textContaining('1. Barbell Back Squat');
    Future<void> open() async {
      await tester.tap(find.byTooltip('Jump to lift'));
      await tester.pumpAndSettle();
      expect(entry, findsOneWidget);
    }

    await show(WorkoutCardImage(card: card('Back Squat')));
    await open();
    final staleJump = tester
        .widget<TextButton>(
          find.ancestor(of: entry, matching: find.byType(TextButton)),
        )
        .onPressed!;
    final staleBack = tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Back to card'))
        .onPressed!;
    // The same content read again is not a change.
    await show(WorkoutCardImage(card: card('Back Squat')));
    expect(entry, findsOneWidget);
    await show(WorkoutCardImage(card: card('Goblet Squat')));
    expect(find.text('Jump to lift'), findsNothing);
    expect(entry, findsNothing);

    await show(WorkoutCardImage(card: card('Back Squat')));
    await open();
    // A queued choice cannot close a newly opened picker.
    staleJump();
    staleBack();
    await tester.pumpAndSettle();
    expect(entry, findsOneWidget);
    await show(const WorkoutCardImage.loading());
    expect(find.text('Jump to lift'), findsNothing);
    expect(entry, findsNothing);
    await show(WorkoutCardImage(card: card('Back Squat')));
    expect(find.text('Jump to lift'), findsNothing);
    expect(entry, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'retained image controls are inert behind the picker and after close',
    (tester) async {
      final card = project(
        _session([
          _exercise('l1', 'Back Squat', [
            for (var s = 0; s < 30; s++) _set(s, amount: s + 1, weight: 85),
          ]),
        ]),
      )!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkoutCardImage(card: card)),
        ),
      );
      final nextButton = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Next page',
      );
      final next = tester.widget<IconButton>(nextButton).onPressed!;
      final zoom = tester.widget<Slider>(find.byType(Slider)).onChanged!;
      await tester.tap(find.byTooltip('Jump to lift'));
      await tester.pumpAndSettle();
      next();
      zoom(3);
      await tester.tap(find.text('Back to card'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Page 1 of')), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);

      final nextAfterPicker = tester.widget<IconButton>(nextButton).onPressed!;
      final zoomAfterPicker = tester
          .widget<Slider>(find.byType(Slider))
          .onChanged!;
      final slider = tester.element(find.byType(Slider));
      final navigator = Navigator.of(slider);
      unawaited(
        showDialog<void>(
          context: slider,
          builder: (_) => const AlertDialog(title: Text('Cover')),
        ),
      );
      await tester.pumpAndSettle();
      nextAfterPicker();
      zoomAfterPicker(3);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Page 1 of')), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(nextAfterPicker, returnsNormally);
      expect(() => zoomAfterPicker(3), returnsNormally);
    },
  );

  for (final place in ['inactive tab', 'popped workout', 'covered shell']) {
    testWidgets('a retained card button is inert from a $place', (
      tester,
    ) async {
      final store = testStore();
      final start = DateTime(2026, 11, 9, 18);
      await tester.runAsync(() async {
        await store.workouts.seedSession(
          newSession('chosen', start, owner: store.ownerId),
        );
        await store.workouts.finishSession(
          'chosen',
          start.add(const Duration(minutes: 28)),
        );
      });
      await pumpApp(tester, store: store);
      await openTab(tester, 'Train');
      final shell = tester.element(find.byType(Scaffold).first);
      final router = GoRouter.of(shell);
      router.go(ShellDestinations.sessionPath(_day, 'chosen'));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('fs-view-workout-card'));
      final open = tester.widget<FsButton>(button).onPressed!;
      switch (place) {
        case 'inactive tab':
          await openTab(tester, 'Today');
        case 'popped workout':
          router.go(ShellDestinations.trainPath);
          await tester.pumpAndSettle();
        case 'covered shell':
          unawaited(
            showDialog<void>(
              context: tester.element(button),
              builder: (_) => const AlertDialog(title: Text('Cover')),
            ),
          );
          await tester.pumpAndSettle();
      }
      expect(open, returnsNormally);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Workout card · On this device'), findsNothing);
    });
  }

  for (final source in ['plan', 'catalog', 'history']) {
    testWidgets(
      'failed $source hides the image until retry can restore both records and names',
      (tester) async {
        final store = testStore();
        final workouts = store.workouts as TestWorkoutRepository;
        await tester.runAsync(() async {
          for (final (id, date, day, weight) in [
            ('older', DateTime(2026, 11, 2, 18), 1, 95.0),
            ('chosen', DateTime(2026, 11, 9, 18), 8, 135.0),
          ]) {
            await workouts.seedSession(
              newSession(id, date, owner: store.ownerId, planDay: day),
            );
            await workouts.setReps('$id-squat-s0', 5);
            await workouts.setWeight('$id-squat-s0', weight);
            await workouts.finishSession(
              id,
              date.add(const Duration(minutes: 41)),
            );
          }
        });
        var failed = true;
        var catalogReads = 0;
        workouts.failHistoryReads = source == 'history';
        final assets = [
          workoutLibraryProvider.overrideWith((ref) async {
            if (failed && source == 'plan') {
              throw StateError('synthetic private details');
            }
            return library;
          }),
          workoutCardCatalogProvider.overrideWith((ref) async {
            catalogReads++;
            if (failed && source == 'catalog') {
              throw StateError('synthetic private details');
            }
            return catalog;
          }),
        ];
        final container = ProviderContainer(
          retry: (_, _) => null,
          overrides: [localStoreProvider.overrideWithValue(store), ...assets],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: WorkoutCardButton(
                  workout: const WorkoutKey(_day, 'chosen'),
                  ownerId: store.ownerId,
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('fs-view-workout-card')));
        await tester.pumpAndSettle();
        expect(find.text('Could not load the workout card.'), findsOneWidget);
        expect(find.textContaining('private details'), findsNothing);
        expect(find.byType(WorkoutCardImage), findsNothing);
        final staleRetry = tester
            .widget<FsButton>(find.widgetWithText(FsButton, 'TRY AGAIN'))
            .onPressed!;
        if (source == 'catalog') {
          final navigator = Navigator.of(tester.element(find.byType(Dialog)));
          final staleClose = tester
              .widget<IconButton>(
                find.descendant(
                  of: find.byType(CloseButton),
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed!;
          unawaited(
            navigator.push<void>(
              DialogRoute(
                context: tester.element(find.byType(Dialog)),
                builder: (_) => const AlertDialog(title: Text('Cover')),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final coveredReads = catalogReads;
          staleRetry();
          staleClose();
          await tester.pumpAndSettle();
          expect(catalogReads, coveredReads);
          expect(find.text('Cover'), findsOneWidget);
          navigator.pop();
          await tester.pumpAndSettle();
        }
        failed = false;
        workouts.failHistoryReads = false;
        await tester.tap(find.text('TRY AGAIN'));
        await tester.pumpAndSettle();
        expect(find.byType(WorkoutCardImage), findsOneWidget);
        if (source == 'catalog') {
          final restoredReads = catalogReads;
          staleRetry();
          await tester.pumpAndSettle();
          expect(catalogReads, restoredReads);
        }
        for (final term in [
          'FULL BODY A: BACK SQUAT',
          'Barbell Back Squat',
          'Weight PR',
          'Volume PR',
        ]) {
          expect(find.bySemanticsLabel(RegExp(term)), findsOneWidget);
        }
        // Same nominal owner, different store. Even this must drop all pixels.
        container.updateOverrides([
          localStoreProvider.overrideWithValue(testStore()),
          ...assets,
        ]);
        await tester.pumpAndSettle();
        expect(find.byType(WorkoutCardImage), findsNothing);
        expect(find.bySemanticsLabel(RegExp('Back Squat')), findsNothing);
        expect(
          find.text('This workout is no longer available.'),
          findsOneWidget,
        );
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(staleRetry, returnsNormally);
      },
    );
  }

  test('project only a finished workout of the current owner', () {
    final exercises = [
      _exercise('l1', 'Back Squat', [_set(0, amount: 5, weight: 135)]),
    ];
    expect(project(null), isNull);
    expect(project(_session(exercises, finished: false)), isNull);
    expect(project(_session(exercises, owner: ownerB)), isNull);
    expect(project(_session(exercises)), isNotNull);
  });

  test(
    'use saved date and duration, bundled title, and actual swapped movement',
    () {
      // Its plan was Back Squat. The stored movement is Goblet Squat, while
      // the stored name is stale and still names the planned lift.
      final swapped = _exercise('swapped', 'Goblet Squat', [
        _set(0, amount: 5, weight: 45),
      ], name: library.nameFor('Back Squat', WorkoutPlan.defaultEquipment));
      final card = project(_session([swapped]))!;
      expect(card.title, 'Full Body A: Back Squat');
      expect(card.day, _day);
      expect(card.duration, const Duration(minutes: 30));
      expect(card.volumeLb, 225);
      expect(
        card.exercises.single.name,
        library.nameFor('Goblet Squat', WorkoutPlan.defaultEquipment),
      );
      expect(card.exercises.single.name, isNot(swapped.name));
      expect(card.exercises.single.weightPr, isFalse);
      expect(card.exercises.single.volumePr, isFalse);
    },
  );

  test(
    'private titles and custom names project only as the approved labels',
    () {
      // These are the stored markers of a personal workout on #202.
      final personal = _session(
        [
          _exercise('private-exercise-id', 'own:private rehab appointment', [
            _set(0, amount: 5, weight: 20),
          ]),
        ],
        program: 'Member workout',
        sessionType: 'Member workout',
        planDay: 0,
        planWeek: 0,
      );
      final card = project(personal)!;
      expect(card.title, 'My own workout');
      expect(card.exercises.single.name, 'Another exercise');
      expect(card.volumeLb, 100);
    },
  );

  test('unknown sources leave titles absent and never echo a name or ID', () {
    final unmatched = _session([
      _exercise('l1', _privateExercise, [_set(0, amount: 5, weight: 20)]),
    ], planWeek: 50);
    final card = project(unmatched)!;
    expect(card.title, isNull);
    expect(card.exercises.single.name, 'Another exercise');

    final known = _session([
      _exercise('l1', 'Back Squat', [_set(0, amount: 5, weight: 20)]),
    ]);
    final incomplete = project(known, useLibrary: false, useCatalog: false)!;
    expect(incomplete.title, isNull);
    expect(incomplete.exercises.single.name, 'Another exercise');
    expect(incomplete.volumeLb, 100);
    expect(
      project(_session(known.exercises, program: 'Unknown program'))!.title,
      isNull,
    );
    expect(
      project(_session(known.exercises, sessionType: 'Recovery'))!.title,
      isNull,
    );
  });

  test(
    'count every complete set, including warm-ups, with safe units and load',
    () {
      final session = _session([
        _exercise('squat', 'Back Squat', [
          _set(0, amount: 5, weight: 35, warmUp: true),
          _set(0, amount: 5, weight: 100),
          _set(1, weight: 9999),
          _set(2, amount: 91),
          _set(3),
        ], name: 'Dumbbell Goblet Squat'),
        _exercise('pushup', 'Push-Up', [
          _set(0, amount: 9, weight: 10),
        ], weightMode: WeightMode.optional),
        _exercise(
          'plank',
          'Plank',
          [_set(0, amount: 25, weight: 20), _set(1, weight: 8888)],
          measure: SetMeasure.seconds,
          weightMode: WeightMode.optional,
        ),
        _exercise('cardio', 'Zone 2 Cardio', [
          _set(0, amount: 131, weight: 7777, ticked: true),
          _set(1),
        ], measure: SetMeasure.tick),
        _exercise('blank', 'Goblet Squat', [_set(0)]),
      ]);
      final card = project(session)!;
      expect(card.exercises, hasLength(4));
      expect(card.exercises.first.name, 'Dumbbell Goblet Squat');
      expect(card.volumeLb, 765);
      expect(card.volumeLb, session.totals.volumeLb);
      expect(card.exercises.expand((lift) => lift.sets).map(_row), [
        (
          measure: SetMeasure.reps,
          amount: 5,
          load: 35.0,
          warmUp: true,
          added: false,
        ),
        (
          measure: SetMeasure.reps,
          amount: 5,
          load: 100.0,
          warmUp: false,
          added: false,
        ),
        (
          measure: SetMeasure.reps,
          amount: 9,
          load: 10.0,
          warmUp: false,
          added: true,
        ),
        (
          measure: SetMeasure.seconds,
          amount: 25,
          load: 20.0,
          warmUp: false,
          added: true,
        ),
        (
          measure: SetMeasure.tick,
          amount: null,
          load: null,
          warmUp: false,
          added: false,
        ),
      ]);
      expect(() => card.exercises.clear(), throwsUnsupportedError);
      expect(() => card.exercises.first.sets.clear(), throwsUnsupportedError);
    },
  );

  test('reuse earned weight and volume marks without warm-up awards', () {
    final session = _session([
      _exercise('squat', 'Back Squat', [
        _set(0, amount: 5, weight: 220, warmUp: true),
        _set(0, amount: 5, weight: 100),
      ]),
      _exercise('pushup', 'Push-Up', [
        _set(0, amount: 10, weight: 90, warmUp: true),
      ], weightMode: WeightMode.optional),
    ]);
    const historicalDay = '2026-11-02';
    final records = personalRecords(
      session,
      RecordHistory([
        (day: historicalDay, movement: 'Back Squat', weight: 95, volume: 450),
        (day: _day.iso, movement: 'Back Squat', weight: 100, volume: 500),
        (day: historicalDay, movement: 'Push-Up', weight: 1, volume: 1),
        (day: _day.iso, movement: 'Push-Up', weight: 0, volume: 0),
      ], _day.iso),
    );
    final card = project(session, records: records)!;
    expect(card.exercises.map((lift) => (lift.weightPr, lift.volumePr)), [
      (true, true),
      (false, false),
    ]);
    expect(card.volumeLb, 2500);
    final noHistory = project(session)!;
    expect(
      noHistory.exercises.every((lift) => !lift.weightPr && !lift.volumePr),
      isTrue,
    );
  });

  test(
    'recompute the preview and both record marks after reopening SQLite',
    () async {
      final folder = await Directory.systemTemp.createTemp('fs-workout-card-');
      addTearDown(() => folder.delete(recursive: true));
      final store = await openLocalStoreIn(folder, background: false);
      final owner = store.ownerId;
      var closed = false;
      addTearDown(() async {
        if (!closed) await store.close();
      });
      for (final (id, date, day, weight) in [
        ('older', DateTime(2026, 11, 2, 18), 1, 95.0),
        ('chosen', DateTime(2026, 11, 9, 18), 8, 135.0),
      ]) {
        await store.workouts.seedSession(
          newSession(id, date, owner: owner, planDay: day),
        );
        await store.workouts.setReps('$id-squat-s0', 5);
        await store.workouts.setWeight('$id-squat-s0', weight);
        await store.workouts.finishSession(
          id,
          date.add(const Duration(minutes: 41)),
        );
      }
      await store.close();
      closed = true;

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      final session = (await reopened.workouts.readSessionById('chosen'))!;
      final records = personalRecords(
        session,
        await reopened.workouts.recordHistory(
          reopened.ownerId,
          day: session.day,
          movementIds: session.movementIds,
        ),
      );
      final card = projectWorkoutCard(
        session,
        ownerId: reopened.ownerId,
        library: library,
        catalog: catalog,
        records: records,
      )!;
      expect(card.day, _day);
      expect(card.duration, const Duration(minutes: 41));
      expect(card.title, 'Full Body A: Back Squat');
      expect(card.volumeLb, 675);
      final exercise = card.exercises.single;
      expect(exercise.name, 'Barbell Back Squat');
      expect(exercise.sets.single.amount, 5);
      expect(exercise.sets.single.weightLb, 135);
      expect((exercise.weightPr, exercise.volumePr), (true, true));
    },
  );
}
