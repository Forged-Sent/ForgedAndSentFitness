import 'dart:convert';

import '../../../core/local_date.dart';
import 'workout_plan.dart';

/// The Monday of the week [day] is in: the week Train shows.
LocalDate mondayOf(LocalDate day) => day.addDays(1 - day.weekday);

/// The trades he made in one week, and so which day's session each day of it
/// shows (choice A of the record `2026-12-06-train-move-day`).
///
/// A trade changes nothing in his plan. It says, for one week, that two
/// days show each other's session. Every session of the week stays in the
/// week, on one day. The trades themselves are kept, not only what came of
/// them: "Reset week" undoes whole trades.
class WeekOrder {
  /// The plan's own order.
  WeekOrder.planned(LocalDate day, WorkoutPlan plan)
    : this._(
        mondayOf(day),
        scheduleKeyOf(plan),
        const <(LocalDate, LocalDate)>[],
      );

  WeekOrder._(
    this.monday,
    this.scheduleKey,
    Iterable<(LocalDate, LocalDate)> trades,
  ) : trades = List<(LocalDate, LocalDate)>.unmodifiable(trades),
      _from = _orderOf(trades);

  /// Reads what [encode] wrote. Null for anything that is not a list of
  /// trades in the week of [monday]: the plan's own order is then shown.
  static WeekOrder? decode(LocalDate monday, String text) {
    try {
      final map = json.decode(text) as Map<String, dynamic>;
      final trades = <(LocalDate, LocalDate)>[];
      for (final pair in map['trades'] as List<dynamic>) {
        final days = (pair as List<dynamic>).cast<String>();
        if (days.length != 2) return null;
        final a = LocalDate.parse(days.first);
        final b = LocalDate.parse(days.last);
        if (a == b || mondayOf(a) != monday || mondayOf(b) != monday) {
          return null;
        }
        trades.add((a, b));
      }
      return WeekOrder._(monday, map['plan'] as String, trades);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  String encode() => json.encode(<String, Object>{
    'plan': scheduleKey,
    'trades': <List<String>>[
      for (final (a, b) in trades) <String>[a.iso, b.iso],
    ],
  });

  /// What in a plan decides which session falls on which day. An order made
  /// under one schedule means nothing under another, so a change of plan
  /// sets his trades aside.
  static String scheduleKeyOf(WorkoutPlan plan) => <Object>[
    plan.program,
    plan.start.iso,
    plan.restWeekday,
    plan.liftWeekdays.join(','),
    plan.fourthDay,
  ].join('|');

  static Map<LocalDate, LocalDate> _orderOf(
    Iterable<(LocalDate, LocalDate)> trades,
  ) {
    final from = <LocalDate, LocalDate>{};
    for (final (a, b) in trades) {
      final shownByA = from[a] ?? a;
      from[a] = from[b] ?? b;
      from[b] = shownByA;
    }
    from.removeWhere((day, source) => day == source);
    return Map<LocalDate, LocalDate>.unmodifiable(from);
  }

  final LocalDate monday;
  final String scheduleKey;

  /// The trades, in the order he made them.
  final List<(LocalDate, LocalDate)> trades;

  final Map<LocalDate, LocalDate> _from;

  /// The day whose session of the plan [day] shows: itself, unless traded.
  LocalDate sourceOf(LocalDate day) => _from[day] ?? day;

  /// Whether every day shows its own session.
  bool get isPlanned => _from.isEmpty;

  /// Whether this order counts under [plan]: it was made with it, and every
  /// day of every trade is one he could trade, so never his weekly rest
  /// day, and never a day the program does not reach ([inProgram]).
  bool holdsUnder(WorkoutPlan plan, bool Function(LocalDate day) inProgram) {
    bool tradable(LocalDate day) =>
        day.weekday != plan.restWeekday && inProgram(day);
    return scheduleKey == scheduleKeyOf(plan) &&
        trades.every((trade) => tradable(trade.$1) && tradable(trade.$2));
  }

  /// [a] and [b] with the sessions they show now changed over.
  WeekOrder trade(LocalDate a, LocalDate b) {
    assert(a != b && mondayOf(a) == monday && mondayOf(b) == monday);
    final next = WeekOrder._(monday, scheduleKey, <(LocalDate, LocalDate)>[
      ...trades,
      (a, b),
    ]);
    // Back in the plan's order there is nothing left to undo.
    return next.isPlanned
        ? WeekOrder._(monday, scheduleKey, const <(LocalDate, LocalDate)>[])
        : next;
  }

  /// "Reset week": undoes trades whose two days [canMove] still, so that as
  /// many days as can be show their own session again while every other day
  /// keeps what it shows. A trade with a day that is past or started stays,
  /// and so do those that such a day's session came through. Several can go
  /// together where none could alone. Of the ways that put the most days
  /// back, the one that keeps the fewest trades is taken. Where no way puts
  /// back more days than show their own already, the order is left as it
  /// is: a reset takes no day away from the plan.
  WeekOrder reset(bool Function(LocalDate day) canMove) {
    // For each order of the days that can be reached by keeping some of
    // the trades, the fewest that reach it, and how many of those he could
    // still undo. There are no more orders than ways to place six days,
    // however often he traded.
    String shownBy(List<(LocalDate, LocalDate)> trades) {
      final from = _orderOf(trades);
      return <String>[
        for (var i = 0; i < 7; i++)
          (from[monday.addDays(i)] ?? monday.addDays(i)).iso,
      ].join();
    }

    var reached = <String, (int, List<(LocalDate, LocalDate)>)>{
      '': (0, const <(LocalDate, LocalDate)>[]),
    };
    for (final trade in trades) {
      final free = canMove(trade.$1) && canMove(trade.$2);
      final next = <String, (int, List<(LocalDate, LocalDate)>)>{};
      void reach(int undoable, List<(LocalDate, LocalDate)> kept) {
        final key = shownBy(kept);
        final known = next[key];
        if (known == null || undoable < known.$1) next[key] = (undoable, kept);
      }

      for (final (undoable, kept) in reached.values) {
        if (free) reach(undoable, kept);
        reach(free ? undoable + 1 : undoable, <(LocalDate, LocalDate)>[
          ...kept,
          trade,
        ]);
      }
      reached = next;
    }
    int ownDays(Map<LocalDate, LocalDate> from) => <int>[
      for (var i = 0; i < 7; i++) i,
    ].where((i) => !from.containsKey(monday.addDays(i))).length;

    var most = ownDays(_from);
    (int, List<(LocalDate, LocalDate)>)? best;
    for (final way in reached.values) {
      final from = _orderOf(way.$2);
      final keeps = <int>[0, 1, 2, 3, 4, 5, 6].every((i) {
        final day = monday.addDays(i);
        // A gain elsewhere cannot cost a day already back on plan.
        if (!_from.containsKey(day)) return !from.containsKey(day);
        return canMove(day) || (from[day] ?? day) == sourceOf(day);
      });
      if (!keeps) continue;
      final own = ownDays(from);
      if (own > most || (best != null && own == most && way.$1 < best.$1)) {
        most = own;
        best = way;
      }
    }
    if (best == null) return this;
    final left = best.$2;
    return _orderOf(left).isEmpty
        ? WeekOrder._(monday, scheduleKey, const <(LocalDate, LocalDate)>[])
        : WeekOrder._(monday, scheduleKey, left);
  }

  /// What is left of this order for the days in [started] once his plan is
  /// replaced: each keeps the session it shows, and every other day goes
  /// back to its own as far as that allows. Worked out from what the days
  /// show, not from the trades: those of a started day may between them
  /// have changed over two days with no workout.
  WeekOrder keptFor(Set<LocalDate> started) {
    var left = WeekOrder._(
      monday,
      scheduleKey,
      const <(LocalDate, LocalDate)>[],
    );
    for (var i = 0; i < 7; i++) {
      final day = monday.addDays(i);
      if (!started.contains(day)) continue;
      final source = sourceOf(day);
      // Never a day put right before: no two days show the same session.
      final other = <LocalDate>[
        for (var j = 0; j < 7; j++) monday.addDays(j),
      ].firstWhere((shown) => left.sourceOf(shown) == source);
      if (other != day) left = left.trade(day, other);
    }
    return left;
  }

  @override
  bool operator ==(Object other) =>
      other is WeekOrder &&
      other.monday == monday &&
      other.scheduleKey == scheduleKey &&
      other.trades.length == trades.length &&
      <int>[
        for (var i = 0; i < trades.length; i++) i,
      ].every((i) => other.trades[i] == trades[i]);

  @override
  int get hashCode => Object.hash(monday, scheduleKey, Object.hashAll(trades));
}

/// Why a day cannot be traded.
enum MoveBar {
  /// His weekly rest day stays where he put it.
  restDay,

  /// Before today.
  past,

  /// He has started or finished a workout on it.
  started,

  /// The plan holds nothing for it: it has not begun, or it is over.
  noPlan,
}

/// Whether [day] can be traded, and if not why. Null means it can.
///
/// [kind] is what the day shows now. A day given to rest because the
/// optional fourth training day is off can be traded: that is how a workout
/// is moved to a free Saturday.
MoveBar? moveBarOf(
  LocalDate day, {
  required LocalDate today,
  required WorkoutPlan plan,
  required PlanDayKind kind,
  required bool started,
}) {
  if (day.weekday == plan.restWeekday) return MoveBar.restDay;
  if (day.compareTo(today) < 0) return MoveBar.past;
  if (started) return MoveBar.started;
  return switch (kind) {
    PlanDayKind.train || PlanDayKind.off => null,
    PlanDayKind.rest => MoveBar.restDay,
    PlanDayKind.before || PlanDayKind.over => MoveBar.noPlan,
  };
}
