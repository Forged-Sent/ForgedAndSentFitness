/// How the app reads a prescription such as `3 x 5 (RPE 7, rest 2 min)`.
///
/// Every rule here is the prototype's (`index.html`: `parseSets`, `restOf`
/// and the rest bar's base), carried over as it stands and listed in the
/// feature contract for the maintainer to confirm. Whether a set needs a
/// weight is not a rule here: `seed/movements.json` says it for each
/// movement and equipment setup (`weightByEquipment`).
library;

/// What one set of an exercise records.
enum SetMeasure {
  /// A number of reps.
  reps,

  /// A number of seconds.
  seconds,

  /// Nothing to count: the exercise is only marked done.
  tick,
}

/// Whether a set needs a weight. `seed/movements.json` gives one of these
/// by name for each movement and equipment setup, in `weightByEquipment`.
enum WeightMode {
  /// A loaded lift: a set is not logged without its weight.
  required,

  /// A bodyweight lift that can be loaded with a belt, vest or plate. The
  /// weight is the added load and may be left empty.
  optional,

  /// A bodyweight move: no weight is asked for.
  none,
}

/// The sets a prescription asks for.
class SetPlan {
  const SetPlan({required this.targets, required this.measure});

  /// One entry per set: what that set aims for, for example `5`, `6-8` or
  /// `25 sec`.
  final List<String> targets;

  final SetMeasure measure;

  int get count => targets.length;
}

final RegExp _supersetPrefix = RegExp(
  r'^\s*Superset\s+[A-Z]\d+:\s*',
  caseSensitive: false,
);
final RegExp _sentenceEnd = RegExp(r'\.\s');
final RegExp _fromBracket = RegExp(r'\(.*$');
final RegExp _group = RegExp(r'(\d+)\s*x\s*(\d+)', caseSensitive: false);
final RegExp _rampOnly = RegExp(
  r'^\s*\d+\s*x\s*\d+(\s*,\s*\d+\s*x\s*\d+)+\s*$',
  caseSensitive: false,
);
final RegExp _sets = RegExp(
  r'^\s*(\d+)\s*x\s*([^(]+?)\s*(?:\(.*)?$',
  caseSensitive: false,
);
final RegExp _time = RegExp(r'\b(sec|min)\b', caseSensitive: false);

/// The most sets one exercise can have.
const int maxSets = 12;

/// Reads the sets out of [prescription], or returns null when it does not
/// describe sets, as in `12 min easy, conversational pace`. Such an
/// exercise gets one "Done?" row.
///
/// - `3 x 5 (RPE 7, rest 2 min)`: three sets aiming for 5.
/// - `2 x 25 sec`: two timed sets.
/// - `1 x 5, 1 x 3, 1 x 1 (heaviest set last)`: ramp sets, one row each
///   with its own target.
/// - `Superset A1: 3 x 12 (RIR 3). Go straight to A2`: only the sets part
///   counts.
SetPlan? parseSets(String prescription) {
  final body = prescription
      .replaceFirst(_supersetPrefix, '')
      .split(_sentenceEnd)
      .first;
  final bare = body.replaceFirst(_fromBracket, '');

  final groups = _group.allMatches(bare).toList();
  if (groups.length > 1 && _rampOnly.hasMatch(bare)) {
    final targets = <String>[];
    for (final group in groups) {
      final sets = int.parse(group.group(1)!);
      for (var i = 0; i < sets && targets.length < maxSets; i++) {
        targets.add(group.group(2)!);
      }
    }
    return SetPlan(targets: targets, measure: SetMeasure.reps);
  }

  final match = _sets.firstMatch(body);
  if (match == null) return null;
  final count = int.parse(match.group(1)!);
  if (count < 1 || count > maxSets) return null;
  final target = match.group(2)!.trim();
  return SetPlan(
    targets: List<String>.filled(count, target),
    measure: _time.hasMatch(target) ? SetMeasure.seconds : SetMeasure.reps,
  );
}

/// How many set rows [prescription] gives an exercise when a session is
/// started: the sets it asks for, or one row where it describes none.
///
/// A session keeps each exercise's prescription as it was when the session
/// was started, and its rows are numbered from 0 with no gaps. So this
/// also tells which rows came from the plan: the first this many. A row
/// after them is one he added during the workout.
int plannedSetCount(String prescription) => parseSets(prescription)?.count ?? 1;

/// The prescription of an exercise he adds himself: [sets] sets of [reps]
/// reps with [restSeconds] of rest, written as the program writes its own,
/// so it is read by the same rules ([parseSets], [restBaseFor]).
String addedPrescription({
  required int sets,
  required int reps,
  required int restSeconds,
}) => '$sets x $reps (rest $restSeconds sec)';

final RegExp _rest = RegExp(
  r'\brest\s+(\d+(?:\.\d+)?)(?:\s*(?:to|-)\s*(\d+(?:\.\d+)?))?\s*(sec|min)',
  caseSensitive: false,
);

/// The rest written in [prescription], in seconds: `rest 2 min` is 120 and
/// `rest 45 to 60 sec` is 60, the top of the range. 0 if none is written or
/// it is outside 10 seconds to 10 minutes.
int restSecondsIn(String prescription) {
  final match = _rest.firstMatch(prescription);
  if (match == null) return 0;
  final amount = double.parse(match.group(2) ?? match.group(1)!);
  final seconds =
      amount * (match.group(3)!.toLowerCase().startsWith('min') ? 60 : 1);
  return seconds >= 10 && seconds <= 600 ? seconds.round() : 0;
}

final RegExp _supersetFirst = RegExp(
  r'^\s*Superset\s+[A-Z]1:',
  caseSensitive: false,
);
final RegExp _supersetLater = RegExp(
  r'^\s*Superset\s+[A-Z][2-9]:',
  caseSensitive: false,
);

/// True for the first exercise of a superset. It has no rest timer: he
/// goes straight to the next exercise.
bool isSupersetFirst(String prescription) =>
    _supersetFirst.hasMatch(prescription);

/// The rest timer's length when nothing else says so.
const int defaultRestSeconds = 90;

/// The shortest and longest a rest timer can be set to, and the step of
/// its plus and minus buttons.
const int minRestSeconds = 15;
const int maxRestSeconds = 600;
const int restStepSeconds = 15;

/// The rest timer's starting length for [prescription]: the rest it
/// writes, else a minute after the second exercise of a superset, else
/// [defaultRestSeconds].
int restBaseFor(String prescription) {
  final written = restSecondsIn(prescription);
  if (written > 0) return written;
  return _supersetLater.hasMatch(prescription) ? 60 : defaultRestSeconds;
}
