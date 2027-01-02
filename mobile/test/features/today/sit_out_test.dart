import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/sit_out.dart';
import 'package:forged_and_sent/src/features/today/domain/streak.dart';

void main() {
  const start = LocalDate(2026, 12, 29);

  test('seven local dates cross the year and never run back to back', () {
    final history = SitOutHistory.empty.startOn(start)!;
    expect(history.activeOn(start.previous), isNull);
    expect(
      history.activeOn(start)!.endExclusive.previous,
      const LocalDate(2027, 1, 4),
    );
    for (var offset = 0; offset < 7; offset++) {
      expect(history.covers(start.addDays(offset)), isTrue);
    }
    expect(history.activeOn(start.addDays(6)), isNotNull);
    expect(history.activeOn(start.addDays(7)), isNull);
    expect(history.covers(start.addDays(7)), isFalse);
    expect(history.blockOn(start.addDays(7)), SitOutBlock.backToBack);
    expect(history.blockOn(start.addDays(8)), isNull);
  });

  test(
    'a same-day return protects nothing and still uses a confirmed start',
    () {
      final ended = SitOutHistory.empty
          .startOn(start)!
          .returnOn(start, expectedStart: start)!;
      expect(ended.spans.single.start, start);
      expect(ended.spans.single.returnedOn, start);
      expect(ended.covers(start), isFalse);
      expect(ended.activeOn(start), isNull);
      expect(ended.startOn(start), isNull);
      final next = ended.startOn(start.addDays(1))!;
      expect(next.startOn(start.addDays(89)), isNull);
      expect(next.blockOn(start.addDays(89)), SitOutBlock.limit);
      expect(next.startOn(start.addDays(90)), isNotNull);
    },
  );

  test('an early return preserves the dates through yesterday', () {
    final returned = start.addDays(3);
    final ended = SitOutHistory.empty
        .startOn(start)!
        .returnOn(returned, expectedStart: start)!;
    expect(ended.covers(returned.previous), isTrue);
    expect(ended.covers(returned), isFalse);
    expect(ended.covers(returned.addDays(1)), isFalse);
    expect(ended.activeOn(returned.previous), isNull);
    expect(ended.blockOn(returned.previous), SitOutBlock.earlierDate);
    expect(ended.blockOn(returned), SitOutBlock.backToBack);
    final nextStart = returned.addDays(1);
    final next = ended.startOn(nextStart)!;
    expect(next.returnOn(nextStart, expectedStart: start), isNull);
    expect(next.returnOn(nextStart.previous, expectedStart: nextStart), isNull);
    expect(next.activeOn(nextStart)!.start, nextStart);
  });

  test(
    'completed days count during sit-out and the first ordinary miss breaks the streak',
    () {
      final history = SitOutHistory.empty.startOn(start)!;
      final completed = <LocalDate, Set<String>>{
        start.addDays(-2): {DayItems.devotional},
        start.previous: {DayItems.devotional},
      };
      int streak(LocalDate today) => StreakRule.devotional.length(
        doneByDay: completed,
        today: today,
        heldOn: history.covers,
      );
      expect(streak(start.addDays(2)), 2);
      completed[start.addDays(2)] = {DayItems.devotional};
      expect(streak(start.addDays(2)), 3);
      expect(streak(start.addDays(7)), 3);
      expect(streak(start.addDays(8)), 0);
    },
  );

  test('bad stored intervals fail closed', () {
    for (final spans in [
      [SitOutSpan(start, returnedOn: start.previous)],
      [SitOutSpan(start, returnedOn: start.addDays(7))],
      [SitOutSpan(start), SitOutSpan(start.addDays(7))],
      [
        SitOutSpan(start),
        SitOutSpan(start.addDays(8)),
        SitOutSpan(start.addDays(89)),
      ],
    ]) {
      expect(() => SitOutHistory.fromSpans(spans), throwsFormatException);
    }
  });
}
