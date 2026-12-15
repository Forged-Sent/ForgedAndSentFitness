import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

/// The rules of trading two days of a week (choice A of the open record
/// `2026-12-06-train-move-day`).
void main() {
  const monday = LocalDate(2026, 11, 9);
  final tuesday = monday.addDays(1);
  final wednesday = monday.addDays(2);
  final thursday = monday.addDays(3);
  final friday = monday.addDays(4);
  final saturday = monday.addDays(5);
  final sunday = monday.addDays(6);
  final plan = WorkoutPlan.startingFor(monday);
  final planned = WeekOrder.planned(friday, plan);

  /// What each day of the week shows, as day numbers 1 to 7.
  List<int> shown(WeekOrder order) => <int>[
    for (var i = 0; i < 7; i++) order.sourceOf(monday.addDays(i)).weekday,
  ];

  test('the plan\'s own order shows every day its own session', () {
    expect(planned.monday, monday);
    expect(planned.isPlanned, isTrue);
    expect(shown(planned), <int>[1, 2, 3, 4, 5, 6, 7]);
  });

  test('a trade changes two days over and no other, also outside the week', () {
    final order = planned.trade(wednesday, saturday);
    expect(shown(order), <int>[1, 2, 6, 4, 5, 3, 7]);
    expect(order.isPlanned, isFalse);
    expect(order.sourceOf(wednesday.addDays(7)), wednesday.addDays(7));
  });

  test('the same trade again puts both back', () {
    final order = planned.trade(wednesday, saturday).trade(saturday, wednesday);
    expect(order.isPlanned, isTrue);
    expect(order, planned);
  });

  test('a day traded twice passes on the session it shows now', () {
    final order = planned.trade(wednesday, friday).trade(friday, saturday);
    expect(shown(order), <int>[1, 2, 5, 4, 6, 3, 7]);
  });

  group('Reset week', () {
    WeekOrder reset(
      WeekOrder order, {
      required LocalDate today,
      LocalDate? started,
    }) => order.reset((day) => day.compareTo(today) >= 0 && day != started);

    test('puts every day back while both days of every trade are to come', () {
      final order = planned.trade(wednesday, friday).trade(friday, saturday);
      expect(reset(order, today: wednesday).isPlanned, isTrue);
    });

    test('leaves a trade alone once one of its days is past or started', () {
      final order = planned.trade(tuesday, friday);
      expect(reset(order, today: wednesday), order);
      expect(reset(order, today: tuesday, started: tuesday), order);
    });

    test('puts back one trade and leaves another that is done', () {
      final order = planned.trade(tuesday, friday).trade(thursday, saturday);
      expect(shown(reset(order, today: wednesday)), <int>[1, 5, 3, 4, 2, 6, 7]);
    });

    test('never changes a past day, however the trades hang together, and '
        'never loses or doubles a session', () {
      final days = <LocalDate>[for (var i = 0; i < 6; i++) monday.addDays(i)];
      // Every order that three trades can make, on every day of the week.
      for (final today in days) {
        for (var n = 0; n < 15 * 15 * 15; n++) {
          final pairs = <(int, int)>[
            for (var i = 0; i < 6; i++)
              for (var j = i + 1; j < 6; j++) (i, j),
          ];
          var order = planned;
          var rest = n;
          for (var k = 0; k < 3; k++) {
            final (i, j) = pairs[rest % 15];
            rest ~/= 15;
            order = order.trade(days[i], days[j]);
          }
          final after = reset(order, today: today);
          expect(shown(after).toSet(), hasLength(7));
          for (final day in days) {
            if (day.compareTo(today) < 0) {
              expect(after.sourceOf(day), order.sourceOf(day));
            } else if (days
                .where((d) => d.compareTo(today) < 0)
                .every((d) => order.sourceOf(d) != day)) {
              expect(after.sourceOf(day), day);
            }
          }
          expect(reset(after, today: today), after);
        }
      }
    });
  });

  group('what is stored', () {
    test('comes back as it was', () {
      final order = planned.trade(wednesday, friday).trade(friday, saturday);
      expect(WeekOrder.decode(monday, order.encode()), order);
    });

    test('anything that is not an order of this week is not read', () {
      String days(Map<String, String> map) =>
          '{"plan":"x","days":{${map.entries.map((e) => '"${e.key}":"${e.value}"').join(',')}}}';
      for (final text in <String>[
        '',
        'null',
        '[]',
        '{}',
        '{"plan":1,"days":{}}',
        days(<String, String>{'2026-11-11': 'Friday'}),
        // One session on two days, and one on none.
        days(<String, String>{
          '2026-11-11': '2026-11-13',
          '2026-11-12': '2026-11-13',
          '2026-11-13': '2026-11-11',
        }),
        days(<String, String>{'2026-11-11': '2026-11-13'}),
        // Days of another week.
        days(<String, String>{
          '2026-11-18': '2026-11-20',
          '2026-11-20': '2026-11-18',
        }),
      ]) {
        expect(WeekOrder.decode(monday, text), isNull, reason: text);
      }
    });

    test('a change of plan that moves days gives another key; a change of '
        'equipment does not', () {
      final key = WeekOrder.scheduleKeyOf(plan);
      expect(
        WeekOrder.scheduleKeyOf(plan.copyWith(equipment: 'Dumbbells Only')),
        key,
      );
      for (final changed in <WorkoutPlan>[
        plan.copyWith(program: 'Built'),
        plan.copyWith(liftWeekdays: const <int>[2, 4, 6]),
        plan.copyWith(fourthDay: true),
        plan.copyWith(start: monday.addDays(7)),
        plan.copyWith(restWeekday: DateTime.saturday),
      ]) {
        expect(WeekOrder.scheduleKeyOf(changed), isNot(key));
      }
    });
  });

  group('which days can be traded', () {
    MoveBar? bar(
      LocalDate day, {
      PlanDayKind kind = PlanDayKind.train,
      bool started = false,
    }) => moveBarOf(
      day,
      today: wednesday,
      plan: plan,
      kind: kind,
      started: started,
    );

    test('today and later, with nothing started', () {
      expect(bar(tuesday), MoveBar.past);
      expect(bar(wednesday), isNull);
      expect(bar(friday), isNull);
      expect(bar(wednesday, started: true), MoveBar.started);
    });

    test('a free day can take a workout; the weekly rest day never does', () {
      expect(bar(saturday, kind: PlanDayKind.off), isNull);
      expect(bar(sunday, kind: PlanDayKind.rest), MoveBar.restDay);
      // Whatever it is said to show.
      expect(bar(sunday), MoveBar.restDay);
    });

    test('a day the plan holds nothing for', () {
      expect(bar(friday, kind: PlanDayKind.before), MoveBar.noPlan);
      expect(bar(friday, kind: PlanDayKind.over), MoveBar.noPlan);
    });
  });
}
