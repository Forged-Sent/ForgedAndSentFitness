import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/clock.dart' show clockCheckInterval;
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_card.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/grace.dart';
import 'package:forged_and_sent/src/features/today/domain/streak.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

const LocalDate _today = LocalDate(2026, 11, 10);

final Finder _card = find.byKey(
  const ValueKey<String>('fs-grace'),
  skipOffstage: false,
);

void main() {
  setUpAll(loadAppFonts);

  final verse = loadBundledLibrary().withVerse(graceReference)!;

  group('the rule', () {
    bool grace(
      List<int> daysAgo, {
      Set<String> item = const <String>{DayItems.devotional},
    }) => graceForYesterday(
      rule: StreakRule.devotional,
      doneByDay: <LocalDate, Set<String>>{
        for (final ago in daysAgo) _today.addDays(-ago): item,
      },
      today: _today,
      workedOutOn: [
        if (item.contains(DayItems.workout))
          for (final ago in daysAgo) _today.addDays(-ago),
      ],
    );

    test('yesterday missed, after a day he read: grace', () {
      expect(grace(<int>[2]), isTrue);
      expect(grace(<int>[30, 29]), isTrue);
    });

    test('yesterday read, or today already: none', () {
      expect(grace(<int>[1]), isFalse);
      expect(grace(<int>[2, 1]), isFalse);
      expect(grace(<int>[2, 0]), isFalse);
    });

    test('a man with nothing done on an earlier day is new, not late: '
        'none', () {
      expect(grace(<int>[]), isFalse);
      expect(grace(<int>[0], item: <String>{DayItems.workout}), isFalse);
    });

    test('a man who trained and never read has missed the devotional: grace; '
        'a workout does not make the day kept, as in the streak (Q6)', () {
      expect(grace(<int>[2], item: <String>{DayItems.workout}), isTrue);
      expect(grace(<int>[1], item: <String>{DayItems.workout}), isTrue);
    });

    test('a day in the future, after the clock was set back, is not a day he '
        'read before', () {
      expect(grace(<int>[-3]), isFalse);
    });
  });

  test('the verse is bundled in the BSB and in the ESV', () {
    expect(verse.reference, graceReference);
    expect(verse.bsbText, isNotEmpty);
    expect(verse.esvText, isNotNull);
  });

  group('on Today (choice A of the decision '
      '2026-12-06-today-grace-reset)', () {
    Future<void> read(AppHarness app, int daysAgo) => app.store.days.record(
      CompletionEvent.complete(
        id: eid('read-$daysAgo'),
        ownerId: app.ownerId,
        item: DayItems.devotional,
        tappedAt: referenceTime.subtract(Duration(days: daysAgo)),
      ),
    );

    Future<AppHarness> openAfter(
      WidgetTester tester,
      List<int> daysAgo, {
      Size size = phone,
      double textScale = 1,
    }) async {
      final app = await pumpApp(tester, size: size, textScale: textScale);
      await tester.runAsync(() async {
        for (final ago in daysAgo) {
          await read(app, ago);
        }
      });
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('the day after a missed day: the line with its verse, BSB '
        'first, and the streak line as it was', (tester) async {
      await openAfter(tester, <int>[3, 2]);
      expect(_card, findsOneWidget);
      expect(find.text(graceLine), findsOneWidget);
      expect(find.textContaining(verse.bsbText), findsOneWidget);
      expect(find.text(ScriptureNotices.bsb), findsOneWidget);
      expect(find.text(ScriptureNotices.esv), findsNothing);
      // Decision Q6: the streak is over, and the line says what it said.
      expect(find.text('START TODAY. GRACE FOR YESTERDAY.'), findsOneWidget);
      expect(find.text('0 DAYS'), findsOneWidget);
      // It stands above the boxes and is none of them.
      expect(find.text('0/7'), findsOneWidget);
    });

    testWidgets('the ESV tab shows the ESV with Crossway\'s notice (Q7)', (
      tester,
    ) async {
      await openAfter(tester, <int>[2]);
      await tapVisible(
        tester,
        find.descendant(of: _card, matching: find.text('ESV')),
      );
      expect(find.textContaining(verse.esvText!), findsOneWidget);
      expect(find.text(ScriptureNotices.esv), findsOneWidget);
    });

    testWidgets('it goes when he has read today\'s, and his streak is one '
        'day, not three', (tester) async {
      await openAfter(tester, <int>[3, 2]);
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      expect(_card, findsNothing);
      await scrollTodayToTop(tester);
      expect(find.text('1 DAY'), findsOneWidget);
    });

    testWidgets('it checks no box, for today or for the day he missed', (
      tester,
    ) async {
      final app = await openAfter(tester, <int>[2]);
      expect(_card, findsOneWidget);
      final done = await tester.runAsync(
        () => app.store.days.watchDoneByDay(app.ownerId).first,
      );
      done!.removeWhere((LocalDate day, Set<String> items) => items.isEmpty);
      expect(done, <LocalDate, Set<String>>{
        _today.previous.previous: <String>{DayItems.devotional},
      });
    });

    testWidgets('a man past his first orders who has done nothing yet, and a '
        'man who read yesterday, have the boxes in the same place, under the '
        'header', (tester) async {
      await openAfter(tester, <int>[]);
      expect(_card, findsNothing);
      final before = tester.getTopLeft(find.byType(FsBoxRow).first);
      // Nothing between the ring's panel and the card of the boxes.
      expect(
        find.ancestor(
          of: find.byType(FsBoxRow).first,
          matching: find.byType(FsCard),
        ),
        findsOneWidget,
      );

      await openAfter(tester, <int>[2, 1]);
      expect(_card, findsNothing);
      expect(tester.getTopLeft(find.byType(FsBoxRow).first), before);
    });

    testWidgets('it comes at midnight with the app open, after a day he did '
        'not read', (tester) async {
      final app = await openAfter(tester, <int>[1]);
      expect(_card, findsNothing);
      app.clock.time = DateTime(2026, 11, 11, 0, 0, 1);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();
      expect(_card, findsOneWidget);
    });

    testWidgets('the next day\'s card opens in the BSB again, also when he '
        'left yesterday\'s in the ESV', (tester) async {
      final app = await openAfter(tester, <int>[2]);
      await tapVisible(
        tester,
        find.descendant(of: _card, matching: find.text('ESV')),
      );
      expect(find.text(ScriptureNotices.esv), findsOneWidget);
      app.clock.time = referenceTime.add(const Duration(days: 1));
      await backgroundAndResume(tester);
      expect(_card, findsOneWidget);
      expect(find.text(ScriptureNotices.esv), findsNothing);
      expect(find.textContaining(verse.bsbText), findsOneWidget);
    });

    testWidgets('it fits the smallest iPhone at its largest text', (
      tester,
    ) async {
      await openAfter(
        tester,
        <int>[2],
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await tester.scrollUntilVisible(_card, 200, scrollable: todayScrollable);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Down to the end of the longer notice, the ESV's.
      await tapVisible(
        tester,
        find.descendant(of: _card, matching: find.text('ESV')),
      );
      await tester.scrollUntilVisible(
        find.text(ScriptureNotices.esv),
        200,
        scrollable: todayScrollable,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text(ScriptureNotices.esv)),
        alignment: 1,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text(ScriptureNotices.esv)).dy,
        lessThanOrEqualTo(667),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
