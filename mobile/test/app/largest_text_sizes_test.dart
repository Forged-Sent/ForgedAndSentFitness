import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/journal/presentation/write_it_down.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import '../features/workout/workout_repository_contract.dart'
    show exercise, newSession;
import '../support/fs_test_support.dart';

// What the built screens do where their words do not fit at the largest
// text sizes: the maintainer's decision Workout-Q21 (record
// `2026-12-09-text-that-does-not-fit-at-the-largest-sizes`), choice A, "fix
// all six". One group for each finding, in the record's order.
//
// Each fix changes only what did not fit. So beside the test at the large
// size, which failed before the fix, each group has one at the default size
// that shows the old arrangement is still the one drawn there.

/// The phones the findings were seen on, in points.
const Size _iphone17 = Size(402, 874);
const Size _iphoneSe = Size(375, 667);

/// The largest size under Larger Text on an iPhone.
const double _largest = 3.12;

/// The default text size on the screen the golden images are drawn on, on
/// the iPhone 17 and on the iPhone SE.
const List<(String, Size)> _atDefault = <(String, Size)>[
  ('the screen of the golden images', phone),
  ('an iPhone 17', _iphone17),
  ('an iPhone SE', _iphoneSe),
];

/// Whether [inner] lies inside [outer], to a hundredth of a point.
bool _within(Rect inner, Rect outer) =>
    inner.left >= outer.left - 0.01 &&
    inner.top >= outer.top - 0.01 &&
    inner.right <= outer.right + 0.01 &&
    inner.bottom <= outer.bottom + 0.01;

void main() {
  setUpAll(loadAppFonts);

  group('1. the journal hint under the reading', () {
    Future<Finder> hintUnderTheReading(WidgetTester tester) async {
      await openDevotional(tester);
      await tester.ensureVisible(journalBox);
      await tester.pumpAndSettle();
      final hint = find.descendant(
        of: journalBox,
        matching: find.text(WriteItDownText.hint),
      );
      expect(hint, findsOneWidget);
      return hint;
    }

    for (final (name, size) in <(String, Size)>[
      ('an iPhone 17', _iphone17),
      ('an iPhone SE', _iphoneSe),
    ]) {
      testWidgets('shows every word at 3.12 times the text size on $name', (
        tester,
      ) async {
        await pumpApp(tester, size: size, textScale: _largest);
        final hint = await hintUnderTheReading(tester);

        // The words drawn, line by line, are the whole hint: none is cut
        // off or replaced by "…".
        expect(linesOf(tester, hint).join(' '), WriteItDownText.hint);
        expect(paragraphOf(tester, hint).didExceedMaxLines, isFalse);
        // And the box holds them.
        expect(
          _within(tester.getRect(hint), tester.getRect(journalBox)),
          isTrue,
          reason:
              'hint ${tester.getRect(hint)} in box '
              '${tester.getRect(journalBox)}',
        );
        expect(tester.takeException(), isNull);
      });
    }

    for (final (name, size) in _atDefault) {
      testWidgets('at the default size on $name it needs no more than the '
          'three lines it always had', (tester) async {
        await pumpApp(tester, size: size);
        final hint = await hintUnderTheReading(tester);

        expect(linesOf(tester, hint).join(' '), WriteItDownText.hint);
        expect(linesOf(tester, hint).length, lessThanOrEqualTo(3));
      });
    }
  });

  group('2. "+ added" in the weight box of a bodyweight lift', () {
    final hint = find.descendant(
      of: weightField(0, 0),
      matching: find.text('+ added'),
    );

    /// A workout under way whose one lift may take added weight, with its
    /// first set row in view.
    Future<void> openBodyweightLift(
      WidgetTester tester, {
      required Size size,
      double textScale = 1,
    }) async {
      final app = await pumpApp(
        tester,
        size: size,
        textScale: textScale,
        clock: TestClock(liftingEvening),
      );
      await tester.runAsync(
        () => app.store.workouts.startSession(
          newSession(
            'fit',
            liftingEvening,
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise(
                'pull',
                position: 0,
                movementId: 'Pull-Up',
                prescription: '3 x 8',
                weightMode: WeightMode.optional,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, weightField(0, 0));
      expect(hint, findsOneWidget);
    }

    for (final (name, size, scale) in <(String, Size, double)>[
      ('2.0 times the text size on an iPhone SE', _iphoneSe, 2.0),
      ('3.12 times the text size on an iPhone SE', _iphoneSe, _largest),
      ('3.12 times the text size on an iPhone 17', _iphone17, _largest),
    ]) {
      testWidgets('is whole, in smaller letters, at $name', (tester) async {
        await openBodyweightLift(tester, size: size, textScale: scale);

        // Every letter is laid out: the line is as wide as its words, and
        // nothing of it fades away at the box's edge.
        final line = paragraphOf(tester, hint);
        expect(
          line.size.width,
          greaterThanOrEqualTo(
            line.getMaxIntrinsicWidth(double.infinity) - 0.01,
          ),
        );
        expect(line.debugHasOverflowShader, isFalse);
        // And every letter is drawn inside the box.
        final drawn = tester.getRect(hint);
        expect(
          _within(drawn, tester.getRect(weightField(0, 0))),
          isTrue,
          reason: 'hint $drawn in box ${tester.getRect(weightField(0, 0))}',
        );
        // It was made smaller to fit, not left at its own size.
        expect(drawn.width, lessThan(line.size.width));
        expect(tester.takeException(), isNull);
      });
    }

    for (final (name, size) in _atDefault) {
      testWidgets('at the default size on $name it is drawn at its own size, '
          'in the middle of the box', (tester) async {
        await openBodyweightLift(tester, size: size);

        final line = paragraphOf(tester, hint);
        final drawn = tester.getRect(hint);
        expect(line.debugHasOverflowShader, isFalse);
        expect(
          drawn.width,
          moreOrLessEquals(line.getMaxIntrinsicWidth(double.infinity)),
        );
        expect(drawn.height, moreOrLessEquals(line.size.height));
        expect(
          drawn.center.dx,
          moreOrLessEquals(tester.getRect(weightField(0, 0)).center.dx),
        );
        expect(
          drawn.center.dy,
          moreOrLessEquals(tester.getRect(weightField(0, 0)).center.dy),
        );
      });
    }
  });
}
