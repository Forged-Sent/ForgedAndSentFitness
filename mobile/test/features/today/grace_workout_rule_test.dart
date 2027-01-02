import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/grace.dart';
import 'package:forged_and_sent/src/features/today/domain/streak.dart';

// FNS-002, A line of grace: he did something in the app, a devotional or a
// workout, on a day before today. The optional fourth day's workout, done
// while that day is off, checks no box (record
// 2026-12-05-rest-day-activity, choice A).

void main() {
  const monday = LocalDate(2026, 11, 16);
  const saturday = LocalDate(2026, 11, 14);

  bool grace(
    Map<LocalDate, Set<String>> doneByDay,
    List<LocalDate> workedOutOn,
  ) => graceForYesterday(
    rule: StreakRule.devotional,
    doneByDay: doneByDay,
    today: monday,
    workedOutOn: workedOutOn,
  );

  test('a workout finished on an earlier day is something he did: grace', () {
    expect(grace(<LocalDate, Set<String>>{}, const <LocalDate>[]), isFalse);
    expect(
      grace(<LocalDate, Set<String>>{}, const <LocalDate>[saturday]),
      isTrue,
    );
  });

  test('one of today, or of a later day, is not an earlier day', () {
    expect(
      grace(<LocalDate, Set<String>>{}, const <LocalDate>[
        monday,
        LocalDate(2026, 11, 20),
      ]),
      isFalse,
    );
  });

  test('a workout keeps no day: read yesterday or today, no grace', () {
    for (final read in <LocalDate>[monday.previous, monday]) {
      final doneByDay = <LocalDate, Set<String>>{
        read: <String>{DayItems.devotional},
      };
      expect(grace(doneByDay, const <LocalDate>[saturday]), isFalse);
      expect(
        missedYesterday(
          rule: StreakRule.devotional,
          doneByDay: doneByDay,
          today: monday,
        ),
        isFalse,
      );
    }
    expect(
      missedYesterday(
        rule: StreakRule.devotional,
        doneByDay: <LocalDate, Set<String>>{},
        today: monday,
      ),
      isTrue,
    );
  });

  test('a filed workout box does not establish when it was finished', () {
    expect(
      graceForYesterday(
        rule: StreakRule.devotional,
        doneByDay: <LocalDate, Set<String>>{
          saturday: <String>{DayItems.workout},
        },
        today: monday,
      ),
      isFalse,
    );
    expect(
      graceForYesterday(
        rule: StreakRule.devotional,
        doneByDay: <LocalDate, Set<String>>{},
        today: monday,
      ),
      isFalse,
    );
  });
}
