import 'workout_session.dart';

// The order he gives the exercises of a workout in progress. The
// maintainer's decision of 2026-12-12 (record 2026-12-05-reorder-exercises,
// choice A): a new order holds for that session only, and the two lifts of
// a superset move together as one block. Next week the plan's order comes
// back, because a new session is made from the plan, never from an
// earlier session.

/// The blocks [session]'s exercises are moved in, in the order they stand:
/// each exercise on its own, and the exercises of the superset together,
/// in their own order, as one block.
///
/// The superset is the one the session holds. A session that holds no
/// mark, or one that does not fit its exercises, has no superset here
/// either, and each exercise is a block of its own.
List<List<SessionExercise>> exerciseBlocks(WorkoutSession session) {
  final superset = session.planSupersetPlaces;
  final blocks = <List<SessionExercise>>[];
  final exercises = session.exercises;
  for (var i = 0; i < exercises.length; i++) {
    if (superset.isNotEmpty && i == superset.first) {
      blocks.add(<SessionExercise>[
        for (final place in superset) exercises[place],
      ]);
      i = superset.last;
    } else {
      blocks.add(<SessionExercise>[exercises[i]]);
    }
  }
  return blocks;
}

/// The ids of [session]'s exercises in the order they stand once the block
/// at [from] stands at [to]: places in [exerciseBlocks], counted from 0.
/// The order as it is when either place is outside the blocks.
List<String> orderWithBlockMoved(WorkoutSession session, int from, int to) {
  final blocks = exerciseBlocks(session);
  if (from >= 0 && from < blocks.length && to >= 0 && to < blocks.length) {
    blocks.insert(to, blocks.removeAt(from));
  }
  return <String>[
    for (final block in blocks)
      for (final exercise in block) exercise.id,
  ];
}

/// Whether [ids] is an order he can give [session]'s exercises: each of
/// them once and nothing else, with the exercises of its superset next to
/// each other in their own order.
bool isExerciseOrder(WorkoutSession session, List<String> ids) {
  final exercises = session.exercises;
  if (ids.length != exercises.length) return false;
  final known = <String>{for (final exercise in exercises) exercise.id};
  if (ids.toSet().length != ids.length || !known.containsAll(ids)) {
    return false;
  }
  final superset = <String>[
    for (final place in session.planSupersetPlaces) exercises[place].id,
  ];
  if (superset.isEmpty) return true;
  final first = ids.indexOf(superset.first);
  for (var i = 1; i < superset.length; i++) {
    if (first + i >= ids.length || ids[first + i] != superset[i]) return false;
  }
  return true;
}

/// [session] with its exercises in the order [ids], which
/// [isExerciseOrder] must accept: each exercise's position is its new
/// place, and the superset mark names the places its exercises then stand
/// at. An invalid mark is cleared if the new order would make it valid.
WorkoutSession sessionInOrder(WorkoutSession session, List<String> ids) {
  final byId = <String, SessionExercise>{
    for (final exercise in session.exercises) exercise.id: exercise,
  };
  final exercises = List<SessionExercise>.unmodifiable(<SessionExercise>[
    for (var place = 0; place < ids.length; place++)
      _atPlace(byId[ids[place]]!, place),
  ]);
  return WorkoutSession(
    id: session.id,
    ownerId: session.ownerId,
    day: session.day,
    program: session.program,
    planDay: session.planDay,
    planWeek: session.planWeek,
    title: session.title,
    sessionType: session.sessionType,
    minutes: session.minutes,
    startedAtUtc: session.startedAtUtc,
    startUtcOffset: session.startUtcOffset,
    finishedAtUtc: session.finishedAtUtc,
    finishUtcOffset: session.finishUtcOffset,
    finishEventId: session.finishEventId,
    superset: session.supersetInExerciseOrder(exercises),
    exercises: exercises,
    sendState: session.sendState,
    refusalReason: session.refusalReason,
  );
}

/// [exercise] as it is, standing at [place].
SessionExercise _atPlace(SessionExercise exercise, int place) =>
    SessionExercise(
      id: exercise.id,
      position: place,
      added: exercise.added,
      movementId: exercise.movementId,
      name: exercise.name,
      prescription: exercise.prescription,
      measure: exercise.measure,
      weightMode: exercise.weightMode,
      restBaseSeconds: exercise.restBaseSeconds,
      restEndsAtUtc: exercise.restEndsAtUtc,
      restPausedSeconds: exercise.restPausedSeconds,
      sets: exercise.sets,
    );

/// An added exercise can be moved ahead of a superset. Its removal shifts
/// the list indices even though the other rows keep their stored positions.
List<int> supersetAfterRemoval(WorkoutSession session, String id) =>
    session.supersetInExerciseOrder([
      for (final exercise in session.exercises)
        if (exercise.id != id) exercise,
    ]);
