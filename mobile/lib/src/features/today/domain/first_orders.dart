import '../../../core/local_date.dart';

/// One of a new man's first steps on Today.
enum FirstOrder {
  /// Read today's devotional and say Amen.
  devotional('Read today\u2019s devotional', command: 'Stand firm'),

  /// Finish a workout.
  workout('Log your first workout', command: 'Be strong');

  const FirstOrder(this.title, {required this.command});

  final String title;

  /// The small caps line above it: the one its box on Today carries.
  final String command;
}

/// The first steps Today shows, each with whether it is done, or none.
///
/// [devotionalDone] is whether he has read today's, as the step says, and
/// [workoutDone] whether he has finished a workout on any day.
/// [workoutToday] is whether he could start a workout today: on any other
/// day that step is left out, with no reason given. [gone] is whether the
/// list was closed, or went because every step it showed was done; it never
/// comes back.
List<({FirstOrder order, bool done})> firstStepsFor({
  required bool gone,
  required bool devotionalDone,
  required bool workoutDone,
  required bool workoutToday,
}) {
  if (gone) return const <({FirstOrder order, bool done})>[];
  return <({FirstOrder order, bool done})>[
    (order: FirstOrder.devotional, done: devotionalDone),
    if (workoutToday) (order: FirstOrder.workout, done: workoutDone),
  ];
}

/// Whether, by the end of one of the earlier days [readOn], every step the
/// list showed that day was done: he had read that day's devotional, and had
/// finished a workout by then or could not have started one that day. The
/// list went then, so it does not come back on a later day, also when the app
/// was stopped before that was kept.
///
/// [firstWorkoutFinishedOn] is the day he first finished a workout, not the
/// day it is filed under: one begun on Monday and finished on Wednesday was
/// not done on Monday.
bool firstStepsWereDone({
  required Iterable<LocalDate> readOn,
  required LocalDate? firstWorkoutFinishedOn,
  required bool Function(LocalDate day) couldTrainOn,
}) => readOn.any(
  (LocalDate day) =>
      (firstWorkoutFinishedOn != null &&
          firstWorkoutFinishedOn.compareTo(day) <= 0) ||
      !couldTrainOn(day),
);
