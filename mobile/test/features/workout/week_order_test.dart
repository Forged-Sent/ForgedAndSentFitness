import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

/// The rules of trading two days of a week (choice A of the record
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

    test('a trade whose one day is past stays whole, also where its other '
        'day was traded on', () {
      // Wednesday was traded twice. Both trades have it as a day.
      final order = planned.trade(wednesday, friday).trade(wednesday, saturday);
      expect(reset(order, today: thursday), order);
      expect(reset(order, today: wednesday, started: wednesday), order);
      expect(reset(order, today: wednesday).isPlanned, isTrue);
    });

    test('two trades that cancel each other are not something to undo', () {
      final order = planned
          .trade(monday, tuesday)
          .trade(wednesday, friday)
          .trade(wednesday, friday);
      expect(reset(order, today: tuesday), order);
    });

    test('a trade stays if a past day\'s session came through it', () {
      // Friday's session went to Saturday, and from there to Monday.
      final order = planned.trade(friday, saturday).trade(monday, saturday);
      expect(order.sourceOf(monday), friday);
      expect(reset(order, today: tuesday), order);
    });

    test('never changes a past day, whatever three trades he made, never '
        'loses or doubles a session, and leaves no trade it could undo', () {
      final days = <LocalDate>[for (var i = 0; i < 6; i++) monday.addDays(i)];
      final pairs = <(LocalDate, LocalDate)>[
        for (var i = 0; i < 6; i++)
          for (var j = i + 1; j < 6; j++) (days[i], days[j]),
      ];
      for (final today in days) {
        bool canMove(LocalDate day) => day.compareTo(today) >= 0;
        for (final first in pairs) {
          for (final second in pairs) {
            for (final third in pairs) {
              var order = planned;
              for (final (a, b) in <(LocalDate, LocalDate)>[
                first,
                second,
                third,
              ]) {
                order = order.trade(a, b);
              }
              final after = order.reset(canMove);
              expect(shown(after).toSet(), hasLength(7));
              for (final day in days) {
                if (!canMove(day)) {
                  expect(after.sourceOf(day), order.sourceOf(day));
                }
              }
              if (order.trades.every((t) => canMove(t.$1) && canMove(t.$2))) {
                expect(after.isPlanned, isTrue);
              }
              if (order.trades.every((t) => !canMove(t.$1) || !canMove(t.$2))) {
                expect(after, order);
              }
              expect(after.reset(canMove), after);
              // What it comes to, with the fewest trades: two trades of
              // the same two days cancel, and undoing one of them alone
              // is not a way to put anything back.
              WeekOrder of(Iterable<(LocalDate, LocalDate)> trades) =>
                  trades.fold(planned, (o, t) => o.trade(t.$1, t.$2));
              final made = after.trades;
              var fewest = made;
              for (var bits = 0; bits < 1 << made.length; bits++) {
                final some = <(LocalDate, LocalDate)>[
                  for (var i = 0; i < made.length; i++)
                    if (bits & (1 << i) != 0 ||
                        !canMove(made[i].$1) ||
                        !canMove(made[i].$2))
                      made[i],
                ];
                if (some.length < fewest.length &&
                    listEquals(shown(of(some)), shown(after))) {
                  fewest = some;
                }
              }
              // Undoing any one of those that he could undo would change
              // a past day.
              for (final trade in fewest) {
                if (!canMove(trade.$1) || !canMove(trade.$2)) continue;
                final without = of(<(LocalDate, LocalDate)>[
                  for (final other in fewest)
                    if (other != trade) other,
                ]);
                expect(
                  days.any(
                    (day) =>
                        !canMove(day) &&
                        without.sourceOf(day) != after.sourceOf(day),
                  ),
                  isTrue,
                  reason: '${order.encode()} on ${today.iso}',
                );
              }
            }
          }
        }
      }
    });
  });

  group('once his plan is replaced', () {
    test('whatever three trades he made and whichever days hold a workout, '
        'those days keep what they show, no session is lost or doubled, and '
        'no two other days are left changed over', () {
      final days = <LocalDate>[for (var i = 0; i < 6; i++) monday.addDays(i)];
      final pairs = <(LocalDate, LocalDate)>[
        for (var i = 0; i < 6; i++)
          for (var j = i + 1; j < 6; j++) (days[i], days[j]),
      ];
      for (final first in pairs) {
        for (final second in pairs) {
          for (final third in pairs) {
            var order = planned;
            for (final (a, b) in <(LocalDate, LocalDate)>[
              first,
              second,
              third,
            ]) {
              order = order.trade(a, b);
            }
            for (var bits = 0; bits < 64; bits++) {
              final started = <LocalDate>{
                for (var i = 0; i < 6; i++)
                  if (bits & (1 << i) != 0) days[i],
              };
              final left = order.keptFor(started);
              expect(shown(left).toSet(), hasLength(7));
              for (final day in started) {
                expect(left.sourceOf(day), order.sourceOf(day));
              }
              for (final (a, b) in left.trades) {
                expect(started.contains(a) || started.contains(b), isTrue);
              }
              // A day with no workout shows another day's session only if
              // a workout holds its own.
              for (final day in days) {
                if (started.contains(day) || left.sourceOf(day) == day) {
                  continue;
                }
                expect(
                  started.any((held) => left.sourceOf(held) == day),
                  isTrue,
                );
              }
            }
          }
        }
      }
    });
  });

  group('what is stored', () {
    test('comes back as it was', () {
      final order = planned.trade(wednesday, friday).trade(friday, saturday);
      expect(WeekOrder.decode(monday, order.encode()), order);
    });

    test('anything that is not a list of trades of this week is not read', () {
      String trades(String list) => '{"plan":"x","trades":$list}';
      for (final text in <String>[
        '',
        'null',
        '[]',
        '{}',
        '{"plan":1,"trades":[]}',
        trades('{}'),
        trades('[["2026-11-11","Friday"]]'),
        trades('[["2026-11-11"]]'),
        trades('[["2026-11-11",13]]'),
        trades('[["2026-11-11","2026-11-11"]]'),
        // Days of another week.
        trades('[["2026-11-18","2026-11-20"]]'),
        trades('[["2026-11-11","2026-11-20"]]'),
      ]) {
        expect(WeekOrder.decode(monday, text), isNull, reason: text);
      }
    });

    test('a stored trade that touches his weekly rest day does not count', () {
      final stored = WeekOrder.decode(
        monday,
        planned
            .trade(friday, saturday)
            .encode()
            .replaceAll(saturday.iso, sunday.iso),
      )!;
      expect(stored.sourceOf(friday), sunday);
      expect(stored.holdsUnder(plan, (_) => true), isFalse);
      final allowed = planned.trade(friday, saturday);
      expect(allowed.holdsUnder(plan, (_) => true), isTrue);
      // Saturday is past the program's last day.
      expect(allowed.holdsUnder(plan, (day) => day != saturday), isFalse);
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
