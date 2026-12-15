import 'dart:convert';

import '../../../core/local_date.dart';
import 'workout_plan.dart';

/// The Monday of the week [day] is in: the week Train shows.
LocalDate mondayOf(LocalDate day) => day.addDays(1 - day.weekday);

/// Which day's session each day of one week shows, after he has traded
/// days (choice A of the open record `2026-12-06-train-move-day`).
///
/// A trade changes nothing in his plan. It says, for one week, that a day
/// shows what the plan holds for another day of that week. Every session of
/// the week stays in the week, on one day.
class WeekOrder {
  /// The plan's own order.
  WeekOrder.planned(LocalDate day, WorkoutPlan plan)
    : this._(
        mondayOf(day),
        scheduleKeyOf(plan),
        const <LocalDate, LocalDate>{},
      );

  WeekOrder._(this.monday, this.scheduleKey, Map<LocalDate, LocalDate> from)
    : _from = Map<LocalDate, LocalDate>.unmodifiable(<LocalDate, LocalDate>{
        for (final entry in from.entries)
          if (entry.key != entry.value) entry.key: entry.value,
      });

  /// Reads what [encode] wrote. Null for anything that is not an order of
  /// the days of the week of [monday]: the plan's own order is then shown.
  static WeekOrder? decode(LocalDate monday, String text) {
    try {
      final map = json.decode(text) as Map<String, dynamic>;
      final from = <LocalDate, LocalDate>{
        for (final entry in (map['days'] as Map<String, dynamic>).entries)
          LocalDate.parse(entry.key): LocalDate.parse(entry.value as String),
      };
      final days = from.keys.toSet();
      if (days.any((day) => mondayOf(day) != monday)) return null;
      // Each session of the days named stands on exactly one of them.
      if (from.values.toSet().length != days.length) return null;
      if (!days.containsAll(from.values)) return null;
      return WeekOrder._(monday, map['plan'] as String, from);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  String encode() => json.encode(<String, Object>{
    'plan': scheduleKey,
    'days': <String, String>{
      for (final entry in _from.entries) entry.key.iso: entry.value.iso,
    },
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

  final LocalDate monday;
  final String scheduleKey;
  final Map<LocalDate, LocalDate> _from;

  /// The day whose session of the plan [day] shows: itself, unless traded.
  LocalDate sourceOf(LocalDate day) => _from[day] ?? day;

  /// Whether every day shows its own session.
  bool get isPlanned => _from.isEmpty;

  /// [a] and [b] with the sessions they show now changed over.
  WeekOrder trade(LocalDate a, LocalDate b) {
    assert(mondayOf(a) == monday && mondayOf(b) == monday);
    return WeekOrder._(monday, scheduleKey, <LocalDate, LocalDate>{
      ..._from,
      a: sourceOf(b),
      b: sourceOf(a),
    });
  }

  /// The plan's order again, as far as the days that may still change allow.
  ///
  /// A day for which [canMove] is false keeps what it shows. Every other
  /// day gets its own session back, unless a kept day shows that one: then
  /// it shows the session the kept day left over.
  WeekOrder reset(bool Function(LocalDate day) canMove) {
    final kept = <LocalDate>{
      for (final day in _from.keys)
        if (!canMove(day)) day,
    };
    final taken = <LocalDate>{for (final day in kept) sourceOf(day)};
    final after = <LocalDate, LocalDate>{
      for (final day in kept) day: sourceOf(day),
    };
    for (final day in _from.keys) {
      if (kept.contains(day) || !taken.contains(day)) continue;
      // Its own session is on a kept day. Follow the trades to the session
      // that no day is getting back.
      var source = sourceOf(day);
      while (!kept.contains(source) && !taken.contains(source)) {
        source = sourceOf(source);
      }
      after[day] = source;
    }
    return WeekOrder._(monday, scheduleKey, after);
  }

  @override
  bool operator ==(Object other) =>
      other is WeekOrder &&
      other.monday == monday &&
      other.scheduleKey == scheduleKey &&
      other._from.length == _from.length &&
      other._from.entries.every((entry) => _from[entry.key] == entry.value);

  @override
  int get hashCode => Object.hash(monday, scheduleKey, _from.length);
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
