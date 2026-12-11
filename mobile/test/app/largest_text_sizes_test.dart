import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_number_field.dart';
import 'package:forged_and_sent/src/design/fs_page_bar.dart';
import 'package:forged_and_sent/src/features/journal/presentation/write_it_down.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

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
const Size _iphoneProMax = Size(440, 956);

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

/// A workout under way whose one lift may take added weight, with its
/// first set row in view.
Future<void> _openBodyweightLift(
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
}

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

    for (final (name, size, scale) in <(String, Size, double)>[
      ('2.0 times the text size on an iPhone SE', _iphoneSe, 2.0),
      ('3.12 times the text size on an iPhone SE', _iphoneSe, _largest),
      ('3.12 times the text size on an iPhone 17', _iphone17, _largest),
    ]) {
      testWidgets('is whole, in smaller letters, at $name', (tester) async {
        await _openBodyweightLift(tester, size: size, textScale: scale);
        expect(hint, findsOneWidget);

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
        await _openBodyweightLift(tester, size: size);
        expect(hint, findsOneWidget);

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

  group('3. the set box he types in, with the keyboard open', () {
    // The number keyboard of an iPhone SE, and its status bar, in points,
    // as measured on the simulator. With them, at 3.12 times the text
    // size, the "‹ Back" row and the workout clock are taller than what
    // is left of the page.
    const double seKeyboard = 235;
    const double seStatusBar = 20;

    final back = find.text('‹ BACK');
    final box = repsField(0, 0);

    Rect page(WidgetTester tester) => tester.getRect(find.byType(WorkoutPage));
    Rect list(WidgetTester tester) => tester.getRect(workoutScrollable);
    ScrollPosition position(WidgetTester tester) =>
        tester.state<ScrollableState>(workoutScrollable).position;
    bool hasKeyboard(WidgetTester tester) => tester
        .widget<EditableText>(
          find.descendant(of: box, matching: find.byType(EditableText)),
        )
        .focusNode
        .hasFocus;
    String typed(WidgetTester tester) => tester
        .widget<EditableText>(
          find.descendant(of: box, matching: find.byType(EditableText)),
        )
        .controller
        .text;

    /// Whether the "‹ Back" row and the clock scroll with the list, which
    /// then begins at the top of the page, or stand fixed above it.
    bool topScrolls(WidgetTester tester) =>
        list(tester).top == page(tester).top;

    /// A workout under way, with the first set's reps box tapped.
    Future<void> tapTheFirstBox(
      WidgetTester tester, {
      required Size size,
      double textScale = 1,
      double statusBar = 0,
    }) async {
      tester.view.padding = FakeViewPadding(top: statusBar);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      await pumpApp(
        tester,
        size: size,
        textScale: textScale,
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      // On a small screen at a large text size the start button is below
      // what the list has built.
      await showOnWorkoutPage(tester, startWorkoutButton);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, box);
      await tester.tap(box);
      await tester.pumpAndSettle();
      expect(hasKeyboard(tester), isTrue);
    }

    /// The phone's keyboard comes up, [height] points tall.
    Future<void> openKeyboard(WidgetTester tester, double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pumpAndSettle();
    }

    Future<void> closeKeyboard(WidgetTester tester) async {
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
    }

    testWidgets('on an iPhone SE at 3.12 times the text size the whole box '
        'is in view above the keyboard, and the "‹ Back" row and the clock '
        'scroll with the list', (tester) async {
      await tapTheFirstBox(
        tester,
        size: _iphoneSe,
        textScale: _largest,
        statusBar: seStatusBar,
      );
      expect(topScrolls(tester), isFalse, reason: 'before the keyboard');

      await openKeyboard(tester, seKeyboard);

      // Nothing overflows, and the box he tapped is whole on the page,
      // which ends where the tab bar begins, above the keyboard.
      expect(tester.takeException(), isNull);
      expect(
        _within(tester.getRect(box), page(tester)),
        isTrue,
        reason: 'box ${tester.getRect(box)} on page ${page(tester)}',
      );
      expect(
        page(tester).bottom,
        lessThanOrEqualTo(_iphoneSe.height - seKeyboard),
      );
      // It kept the keyboard, and takes what he types.
      expect(hasKeyboard(tester), isTrue);
      tester.testTextInput.enterText('8');
      await tester.pumpAndSettle();
      expect(typed(tester), '8');
      expect(
        _within(tester.getRect(box), page(tester)),
        isTrue,
        reason: 'after typing',
      );

      // The top now scrolls with the list: at the start "‹ Back" is at
      // the top of the page, with the space above it that it always
      // has, and it moves when the list is scrolled.
      expect(topScrolls(tester), isTrue);
      position(tester).jumpTo(0);
      await tester.pumpAndSettle();
      expect(position(tester).pixels, 0);
      expect(tester.getRect(find.byType(FsPageBar)).top, page(tester).top + 20);
      final backAtStart = tester.getRect(back).top;
      position(tester).jumpTo(60);
      await tester.pumpAndSettle();
      expect(tester.getRect(back).top, moreOrLessEquals(backAtStart - 60));
      expect(tester.takeException(), isNull);

      // With the keyboard closed the top stands fixed again, and the box
      // has kept what he typed and its place in the list.
      await showOnWorkoutPage(tester, box);
      await closeKeyboard(tester);
      expect(topScrolls(tester), isFalse);
      expect(tester.getRect(back).top, greaterThan(page(tester).top));
      expect(list(tester).top, greaterThan(tester.getRect(back).bottom));
      expect(typed(tester), '8');
      expect(hasKeyboard(tester), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the rows keep their place on the screen when the top begins '
        'to scroll with the list, and when it stands fixed again', (
      tester,
    ) async {
      await tapTheFirstBox(
        tester,
        size: _iphoneSe,
        textScale: _largest,
        statusBar: seStatusBar,
      );
      // No box has the keyboard, so nothing brings a box into view: what
      // moves a row now could only be the top changing its place.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final label = find.text('SET 1').first;
      final before = (tester.getRect(box), tester.getRect(label));
      final scrolledTo = position(tester).pixels;
      expect(scrolledTo, greaterThan(0));

      // The page loses just enough height for the list to have less room
      // than one box.
      await openKeyboard(
        tester,
        list(tester).height - tester.getRect(box).height + 1,
      );
      expect(topScrolls(tester), isTrue);
      expect((tester.getRect(box), tester.getRect(label)), before);
      expect(position(tester).pixels, scrolledTo);

      await closeKeyboard(tester);
      expect(topScrolls(tester), isFalse);
      expect((tester.getRect(box), tester.getRect(label)), before);
      expect(position(tester).pixels, scrolledTo);
      expect(tester.takeException(), isNull);
    });

    for (final (name, size, scale, keyboard)
        in <(String, Size, double, double)>[
          // An iPhone 17's number keyboard with the bar under it, in points.
          (
            'an iPhone 17 at 3.12 times the text size',
            _iphone17,
            _largest,
            291.0,
          ),
          (
            'an iPhone SE at 2.0 times the text size',
            _iphoneSe,
            2.0,
            seKeyboard,
          ),
          for (final (name, size) in _atDefault)
            ('$name at the default size', size, 1.0, 291.0),
        ]) {
      testWidgets('where the list has room for the box nothing changes: '
          '$name', (tester) async {
        await tapTheFirstBox(tester, size: size, textScale: scale);
        final backBefore = tester.getRect(back);

        await openKeyboard(tester, keyboard);

        // The top stands fixed above the list, where it was.
        expect(topScrolls(tester), isFalse);
        expect(tester.getRect(back), backBefore);
        expect(list(tester).top, greaterThan(backBefore.bottom));
        expect(
          list(tester).height,
          greaterThanOrEqualTo(tester.getRect(box).height),
        );
        // And the box is in view above the keyboard, as it was before.
        expect(_within(tester.getRect(box), list(tester)), isTrue);
        position(tester).jumpTo(position(tester).pixels + 40);
        await tester.pumpAndSettle();
        expect(tester.getRect(back), backBefore, reason: 'after a scroll');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a window too short for the top and one box sends the top '
        'into the list at the default size too', (tester) async {
      await tapTheFirstBox(tester, size: phone);
      final room = list(tester).height;

      // What is left for the list is half a box.
      await openKeyboard(tester, room - tester.getRect(box).height / 2);

      expect(tester.takeException(), isNull);
      expect(topScrolls(tester), isTrue);
      expect(_within(tester.getRect(box), page(tester)), isTrue);
      expect(hasKeyboard(tester), isTrue);
    });

    // The page decides from the height its top had when it was last laid
    // out. For a new text size it does not know that height until it has
    // laid the top out once, so there it is right one frame late.
    testWidgets('when the text size is turned up under an open keyboard, the '
        'top scrolls with the list from the second frame on', (tester) async {
      await tapTheFirstBox(tester, size: _iphoneSe, statusBar: seStatusBar);
      await openKeyboard(tester, seKeyboard);
      expect(topScrolls(tester), isFalse);

      tester.platformDispatcher.textScaleFactorTestValue = 2.6;
      await tester.pump();
      // The first frame: the top still fixed, and the list squeezed under
      // it to less than a box.
      expect(topScrolls(tester), isFalse);
      expect(
        list(tester).height,
        lessThan(
          FsNumberField.heightOf(tester.element(find.byType(WorkoutPage))),
        ),
      );
      expect(tester.takeException(), isNull);

      await tester.pump();
      expect(topScrolls(tester), isTrue);
      await tester.pumpAndSettle();
      expect(hasKeyboard(tester), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('where that first frame has a top taller than the page, the '
        'page overflows for that one frame, as it did before, and is right '
        'in the next', (tester) async {
      await tapTheFirstBox(tester, size: _iphoneSe, statusBar: seStatusBar);
      // A keyboard taller than the iPhone SE's.
      await openKeyboard(tester, 260);
      expect(topScrolls(tester), isFalse);
      expect(tester.takeException(), isNull);

      tester.platformDispatcher.textScaleFactorTestValue = _largest;
      await tester.pump();
      final first = tester.takeException();
      expect(first, isA<FlutterError>());
      expect(first.toString(), contains('overflowed'));

      await tester.pump();
      expect(topScrolls(tester), isTrue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The box has kept the keyboard. Where the list shows it is another
      // matter: every row changed its height with the text size, as it
      // does on any page, so he may have to scroll to it.
      expect(hasKeyboard(tester), isTrue);
    });

    for (final scale in <double>[1, 2, _largest]) {
      testWidgets('the room the page keeps for a box is the height of a box '
          'at $scale times the text size', (tester) async {
        await tapTheFirstBox(tester, size: _iphone17, textScale: scale);
        expect(
          FsNumberField.heightOf(tester.element(box)),
          moreOrLessEquals(tester.getRect(box).height, epsilon: 0.5),
        );
      });
    }
  });

  group('4. the label of a set row', () {
    // The column the label stands in, in points.
    const double column = 52;
    final label = find.text('SET 1');

    /// Each word the label draws, line by line.
    List<String> drawnWords(WidgetTester tester) => <String>[
      for (final line in linesOf(tester, label)) ...line.split(' '),
    ];

    testWidgets('keeps its word whole, in smaller letters, at 3.12 times the '
        'text size on an iPhone 17', (tester) async {
      await _openBodyweightLift(tester, size: _iphone17, textScale: _largest);
      expect(label, findsOneWidget);

      // "SET" is not broken into "SE" and "T".
      expect(drawnWords(tester), <String>['SET', '1']);
      // It is drawn inside its column, smaller than its own size.
      final drawn = tester.getRect(label);
      final row = tester.getRect(repsField(0, 0));
      expect(drawn.width, lessThanOrEqualTo(column + 0.01));
      expect(drawn.right, lessThanOrEqualTo(row.left));
      expect(drawn.width, lessThan(paragraphOf(tester, label).size.width));
      expect(tester.takeException(), isNull);
    });

    testWidgets('where its word fits and only the number goes to the next '
        'line, at 2.5 times on an iPhone SE, it is left at its own size', (
      tester,
    ) async {
      await _openBodyweightLift(tester, size: _iphoneSe, textScale: 2.5);

      expect(linesOf(tester, label), <String>['SET', '1']);
      final drawn = tester.getRect(label);
      final line = paragraphOf(tester, label);
      expect(drawn.width, moreOrLessEquals(line.size.width));
      expect(drawn.height, moreOrLessEquals(line.size.height));
    });

    for (final (name, size) in _atDefault) {
      testWidgets('at the default size on $name it is one line at its own '
          'size', (tester) async {
        await _openBodyweightLift(tester, size: size);

        expect(linesOf(tester, label), <String>['SET 1']);
        final drawn = tester.getRect(label);
        final line = paragraphOf(tester, label);
        expect(
          drawn.width,
          moreOrLessEquals(line.getMaxIntrinsicWidth(double.infinity)),
        );
        expect(drawn.height, moreOrLessEquals(line.size.height));
        expect(drawn.left, tester.getRect(repsField(0, 0)).left - 6 - column);
      });
    }
  });

  group('5. the six tab labels', () {
    const labels = <String>['TODAY', 'FUEL', 'TRAIN', 'WALK', 'BOARD', 'RALLY'];

    for (final (name, size) in <(String, Size)>[
      ('an iPhone SE', _iphoneSe),
      ('an iPhone 17', _iphone17),
      ('an iPhone 18 Pro Max', _iphoneProMax),
    ]) {
      testWidgets('stand apart at 3.12 times the text size on $name', (
        tester,
      ) async {
        await pumpApp(tester, size: size, textScale: _largest);
        expect(tester.takeException(), isNull);

        for (var i = 0; i < labels.length; i++) {
          final drawn = tester.getRect(find.text(labels[i]));
          final ownTab = tester.getRect(tab(labels[i]));
          // A gap at each side, inside its own tab.
          expect(
            drawn.left - ownTab.left,
            greaterThanOrEqualTo(3.99),
            reason: '${labels[i]} $drawn in $ownTab',
          );
          expect(
            ownTab.right - drawn.right,
            greaterThanOrEqualTo(3.99),
            reason: '${labels[i]} $drawn in $ownTab',
          );
          // So two labels never touch.
          if (i > 0) {
            final before = tester.getRect(find.text(labels[i - 1]));
            expect(
              drawn.left - before.right,
              greaterThanOrEqualTo(7.99),
              reason: '${labels[i - 1]} $before, ${labels[i]} $drawn',
            );
          }
        }
      });
    }

    for (final (name, size, scale) in <(String, Size, double)>[
      for (final (name, size) in _atDefault)
        ('at the default size on $name', size, 1.0),
      ('at the default size on a 320 by 568 screen', const Size(320, 568), 1.0),
      ('at 1.3 times on a 320 by 568 screen', const Size(320, 568), 1.3),
      ('at 2.0 times on the screen of the golden images', phone, 2.0),
    ]) {
      testWidgets('$name each is drawn at its own size, in the middle of its '
          'tab', (tester) async {
        await pumpApp(tester, size: size, textScale: scale);

        for (final label in labels) {
          final drawn = tester.getRect(find.text(label));
          final line = paragraphOf(tester, find.text(label));
          expect(
            drawn.width,
            moreOrLessEquals(line.getMaxIntrinsicWidth(double.infinity)),
            reason: label,
          );
          expect(drawn.height, moreOrLessEquals(line.size.height));
          expect(
            drawn.center.dx,
            moreOrLessEquals(tester.getRect(tab(label)).center.dx),
            reason: label,
          );
        }
      });
    }
  });

  group('6. the streak line on Today', () {
    // With no streak yet. Its longest word is "YESTERDAY.".
    final line = find.text('START TODAY. GRACE FOR YESTERDAY.');
    final profile = heroButton(FsHeroActionKind.profile);
    const words = <String>['START', 'TODAY.', 'GRACE', 'FOR', 'YESTERDAY.'];

    /// Each word the line draws, line by line.
    List<String> drawnWords(WidgetTester tester) => <String>[
      for (final drawn in linesOf(tester, line)) ...drawn.split(' '),
    ];

    for (final (name, size) in <(String, Size)>[
      ('an iPhone SE', _iphoneSe),
      ('an iPhone 17', _iphone17),
    ]) {
      testWidgets('takes its own row above the round buttons, with every '
          'word whole, at 3.12 times the text size on $name', (tester) async {
        await pumpApp(tester, size: size, textScale: _largest);
        expect(line, findsOneWidget);

        // No word is broken: not "YE" and "STERDAY.".
        expect(drawnWords(tester), words);
        // The line is above the buttons, from the page's left margin, and
        // may use the whole width; the buttons are still at the right.
        final drawn = tester.getRect(line);
        final button = tester.getRect(profile);
        expect(drawn.bottom, lessThanOrEqualTo(button.top));
        expect(drawn.left, 16);
        expect(drawn.right, lessThanOrEqualTo(size.width - 16));
        expect(drawn.right, greaterThan(button.left));
        expect(button.right, size.width - 16);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('stays beside the buttons where its words fit there at 3.12 '
        'times the text size, on an iPhone 18 Pro Max', (tester) async {
      await pumpApp(tester, size: _iphoneProMax, textScale: _largest);

      expect(drawnWords(tester), words);
      final drawn = tester.getRect(line);
      final button = tester.getRect(profile);
      expect(drawn.center.dy, moreOrLessEquals(button.center.dy));
      expect(drawn.right, lessThan(button.left));
    });

    for (final (name, size) in _atDefault) {
      testWidgets('at the default size on $name it is beside the buttons, on '
          'their middle line', (tester) async {
        await pumpApp(tester, size: size);

        expect(drawnWords(tester), words);
        final drawn = tester.getRect(line);
        final button = tester.getRect(profile);
        expect(drawn.left, 16);
        expect(drawn.center.dy, moreOrLessEquals(button.center.dy));
        expect(drawn.right, lessThan(button.left));
        expect(button.right, size.width - 16);
      });
    }
  });
}
