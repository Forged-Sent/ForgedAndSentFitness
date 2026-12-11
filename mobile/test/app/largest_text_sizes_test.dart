import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/journal/presentation/write_it_down.dart';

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
}
