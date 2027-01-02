import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/your_two_card.dart';

import '../../support/fs_test_support.dart';

/// Golden images of Today and the day's reading at 390x844, the size of the
/// prototype reference screenshots in `docs/design/reference/s1-today/`.
///
/// A Flutter render cannot match a browser render pixel for pixel. The
/// maintainer approves each image by eye beside the prototype; after that
/// the image is the baseline and any change to it fails here.
///
/// Compared on Windows only. Text is drawn slightly differently on each
/// operating system, so an image made on one fails on another. On other
/// systems these tests are skipped; no CI lane checks the images yet.
///
/// To redraw them:
/// `flutter test --update-goldens test/features/today/today_golden_test.dart`.
///
/// November 12 has no tag, so two more dates show the tags: February 7
/// (a series line, a headline and the Sent tag) and January 3 (a headline
/// on two lines and the Spirit-led tag).
void main() {
  setUpAll(loadAppFonts);

  final skip = !Platform.isWindows;

  /// The day the prototype references were captured on, so the date, the
  /// mission line and the reading are the same in both.
  TestClock clock() => TestClock(DateTime(2026, 11, 12, 7, 30));

  for (final (name, themeMode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    testWidgets('Today as it opens, $name', (tester) async {
      await pumpApp(tester, themeMode: themeMode, clock: clock());
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/today_$name.png'),
      );
    }, skip: skip);

    testWidgets('his creed, written and still to be written, $name', (
      tester,
    ) async {
      await pumpApp(tester, themeMode: themeMode, clock: clock());
      await showBox(tester, 't_motto');
      await tester.tap(box('t_motto'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/creed_writing_$name.png'),
      );
      await typeInto(
        tester,
        find.descendant(
          of: find.byKey(const ValueKey<String>('fs-creed-box')),
          matching: find.byType(TextField),
        ),
        'Lead my family and train men who train others.',
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-creed-save')),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/creed_$name.png'),
      );
    }, skip: skip);

    testWidgets('Today\'s boxes with the devotional done, $name', (
      tester,
    ) async {
      await pumpApp(tester, themeMode: themeMode, clock: clock());
      await completeDevotional(tester);
      // The card of boxes at the top of the screen.
      final card = find.ancestor(
        of: find.text('Today’s boxes'),
        matching: find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == '_BoxesCard',
        ),
      );
      final position = tester.state<ScrollableState>(todayScrollable).position;
      final top = tester.getTopLeft(card).dy;
      final listTop = tester.getTopLeft(find.byType(TodayPage)).dy;
      position.jumpTo(
        (position.pixels + top - listTop - 12).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/today_boxes_$name.png'),
      );
    }, skip: skip);

    testWidgets('Your two with one checked habit and one empty slot, $name', (
      tester,
    ) async {
      await pumpApp(tester, themeMode: themeMode, clock: clock());
      final add = find.byKey(const ValueKey('fs-add-habit-first'));
      await tester.scrollUntilVisible(add, 150, scrollable: todayScrollable);
      await tapVisible(tester, add);
      final field = find.descendant(
        of: find.byKey(const ValueKey('fs-habit-name')),
        matching: find.byType(TextField),
      );
      await typeInto(tester, field, 'Read ten pages');
      await tapVisible(tester, find.byKey(const ValueKey('fs-save-habit')));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('fs-habit-box-first')),
      );
      final card = find.byType(YourTwoCard);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      final viewport = tester.getRect(todayScrollable);
      final bounds = tester.getRect(card);
      expect(bounds.top, greaterThanOrEqualTo(viewport.top));
      expect(bounds.bottom, lessThanOrEqualTo(viewport.bottom));
      expect(find.text('Done today'), findsOneWidget);
      expect(find.byKey(const ValueKey('fs-add-habit-second')), findsOneWidget);
      await expectLater(card, matchesGoldenFile('goldens/your_two_$name.png'));
    }, skip: skip);

    testWidgets('the reading as it opens, $name', (tester) async {
      await pumpApp(tester, themeMode: themeMode, clock: clock());
      await openDevotional(tester);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/reading_$name.png'),
      );
    }, skip: skip);

    testWidgets('the end of the reading, Amen unlocked, $name', (tester) async {
      await pumpApp(tester, themeMode: themeMode, clock: clock());
      await openDevotional(tester);
      await scrollReaderToEnd(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/reading_end_$name.png'),
      );
    }, skip: skip);

    for (final (tag, day) in <(String, DateTime)>[
      ('sent', DateTime(2026, 2, 7, 7, 30)),
      ('spirit', DateTime(2026, 1, 3, 7, 30)),
    ]) {
      testWidgets('a reading with the $tag tag, $name', (tester) async {
        await pumpApp(tester, themeMode: themeMode, clock: TestClock(day));
        await openDevotional(tester);
        await loadHeroPhoto(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/reading_${tag}_$name.png'),
        );
      }, skip: skip);
    }
  }
}
