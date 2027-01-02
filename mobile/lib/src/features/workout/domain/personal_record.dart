import 'prescription.dart';
import 'workout_session.dart';

typedef RecordGain = ({double now, double before});
typedef PersonalRecord = ({RecordGain? weight, RecordGain? volume});

/// One finished day's working sets for one movement, across all sessions.
typedef LiftDay = ({String day, String movement, double weight, double volume});

/// The best earlier day is compared to this day, never to a lifetime sum.
/// Round once per day to the precision of the weight entry field so that
/// grouping fractional loads in a different order cannot break a tie.
class RecordHistory {
  RecordHistory(Iterable<LiftDay> days, String on) {
    for (final row in days) {
      final movement = row.movement;
      final volume = (row.volume * 10).round() / 10;
      if (row.day == on) {
        volumeToday[movement] = volume;
      } else if (row.day.compareTo(on) < 0) {
        if (row.weight > (heaviestBefore[movement] ?? 0)) {
          heaviestBefore[movement] = row.weight;
        }
        if (volume > (volumeBefore[movement] ?? 0)) {
          volumeBefore[movement] = volume;
        }
      }
    }
  }

  final heaviestBefore = <String, double>{};
  final volumeBefore = <String, double>{};
  final volumeToday = <String, double>{};
}

/// Show both marks once per movement, beside the heaviest contributing
/// exercise on this summary. Only a session with a logged working load
/// can show a mark, even if a different session set a record that day.
Map<String, PersonalRecord> personalRecords(
  WorkoutSession session,
  RecordHistory history,
) {
  if (!session.finished) return const <String, PersonalRecord>{};
  final best = <String, ({String id, double load})>{};
  for (final exercise in session.exercises) {
    if (exercise.measure != SetMeasure.reps) continue;
    final movement = exercise.movementId;
    for (final set in exercise.recordSets) {
      final load = set.weightLb ?? 0;
      if (load > (best[movement]?.load ?? 0)) {
        best[movement] = (id: exercise.id, load: load);
      }
    }
  }
  RecordGain? gain(double? now, double? before) =>
      now != null && before != null && now > before
      ? (now: now, before: before)
      : null;
  final records = <String, PersonalRecord>{};
  for (final MapEntry(key: movement, value: lift) in best.entries) {
    final weight = gain(lift.load, history.heaviestBefore[movement]);
    final volume = gain(
      history.volumeToday[movement],
      history.volumeBefore[movement],
    );
    if (weight != null || volume != null) {
      records[lift.id] = (weight: weight, volume: volume);
    }
  }
  return records;
}
