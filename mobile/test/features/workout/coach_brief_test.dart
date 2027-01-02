import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/data/coach_brief.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

void main() {
  test('every bundled day offers only its original mission, why and focus', () {
    final themes =
        jsonDecode(File('../seed/workout-themes.json').readAsStringSync())
            as Map<String, dynamic>;
    final days =
        jsonDecode(
              File('assets/content/workouts_forged.json').readAsStringSync(),
            )
            as List<dynamic>;
    expect(days, hasLength(365));
    for (final row in days.cast<Map<String, dynamic>>()) {
      final template = row['templateDay'] as int;
      final day = row['day'] as int;
      final brief = coachBriefFor(
        program: WorkoutPlan.defaultProgram,
        day: day,
        week: row['week'] as int,
        sessionType: row['sessionType'] as String,
      );
      final reason = 'plan day $day (template $template)';
      if (template == 7) {
        expect(brief, isNull, reason: reason);
        continue;
      }
      final source = themes['Forged|$template'] as Map<String, dynamic>;
      final lines = source['brief'] as Map<String, dynamic>;
      expect(brief, isNotNull, reason: reason);
      expect(brief!.mission, lines['mission'], reason: reason);
      expect(brief.why, lines['why'], reason: reason);
      expect(brief.focus, lines['focus'], reason: reason);
    }
  });

  test(
    'personal, unknown and inconsistent snapshots cannot borrow a brief',
    () {
      for (final (program, day, week, type) in [
        ('Personal', 1, 1, 'Core'),
        ('Built', 1, 1, 'Core'),
        ('Forged', 1, 1, 'Custom'),
        ('Forged', 1, 1, 'Optional'),
        ('Forged', 7, 1, 'Core'),
        ('Forged', 0, 1, 'Core'),
        ('Forged', 366, 53, 'Recovery'),
        ('Forged', 8, 1, 'Core'),
      ]) {
        expect(
          coachBriefFor(
            program: program,
            day: day,
            week: week,
            sessionType: type,
          ),
          isNull,
        );
      }
    },
  );
}
