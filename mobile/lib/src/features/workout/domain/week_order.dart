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

  /// "Reset week": undoes each trade whose two days [canMove] still, the
  /// latest first. A trade with a day that is past or started stays, and so
  /// does one that such a day's session came through: a day for which
  /// [canMove] is false always keeps what it shows. Where that would change
  /// no day, the order is left as it is.
  WeekOrder reset(bool Function(LocalDate day) canMove) {
    final kept = <LocalDate>[
      for (var i = 0; i < 7; i++)
        if (!canMove(monday.addDays(i))) monday.addDays(i),
    ];
    var left = trades.toList();
    for (var i = left.length - 1; i >= 0; i--) {
      final (a, b) = left[i];
      if (!canMove(a) || !canMove(b)) continue;
      final without = <(LocalDate, LocalDate)>[...left]..removeAt(i);
      final order = _orderOf(without);
      if (kept.every((day) => (order[day] ?? day) == sourceOf(day))) {
        left = without;
        // A later trade may be free to go now.
        i = left.length;
      }
    }
    final after = WeekOrder._(monday, scheduleKey, left);
    final changes = <int>[0, 1, 2, 3, 4, 5, 6].any((i) {
      final day = monday.addDays(i);
      return after.sourceOf(day) != sourceOf(day);
    });
    if (!changes) return this;
    return after.isPlanned
        ? WeekOrder._(monday, scheduleKey, const <(LocalDate, LocalDate)>[])
        : after;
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
