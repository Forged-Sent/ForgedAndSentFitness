part of 'workout_page.dart';

/// Puts the exercises that carry a superset label, which stand next to
/// each other, into one [_SupersetGroup], and leaves the others as they
/// are. [labels] has one entry for each of [frames], null for an exercise
/// outside the superset.
List<Widget> _withSupersets(List<Widget> frames, List<String?> labels) {
  bool marked(int i) => i < labels.length && labels[i] != null;
  final out = <Widget>[];
  var i = 0;
  while (i < frames.length) {
    if (!marked(i)) {
      out.add(frames[i]);
      i++;
      continue;
    }
    final start = i;
    while (i < frames.length && marked(i)) {
      i++;
    }
    // The group's key in the page's list comes from its first exercise's.
    final first = frames[start].key;
    out.add(
      _SupersetGroup(
        key: first is ValueKey<String>
            ? ValueKey<String>('${first.value}-superset')
            : null,
        children: frames.sublist(start, i),
      ),
    );
  }
  return out;
}

/// The exercises of a superset, drawn as one group: a bar down the left
/// and the word "Superset" above them. Which exercises these are comes
/// from the program's own mark for the day, not from the prescription's
/// words.
class _SupersetGroup extends StatelessWidget {
  const _SupersetGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return DecoratedBox(
      key: const ValueKey<String>('fs-superset-group'),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.hairline),
          left: BorderSide(color: colors.accent, width: 3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Semantics(
                header: true,
                label:
                    'Superset of ${children.length} exercises, done one '
                    'after the other',
                child: ExcludeSemantics(
                  child: FsLabelCaps(
                    'Superset',
                    style: FsWorkoutText.statLabel,
                    color: colors.accent,
                  ),
                ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// An exercise's name and prescription over whatever belongs under them,
/// with a hairline above. The prototype's `.wx`.
class _ExerciseFrame extends StatelessWidget {
  const _ExerciseFrame({
    super.key,
    required this.name,
    required this.prescription,
    this.supersetLabel,
    this.headingKey,
    this.children = const <Widget>[],
  });

  final GlobalKey? headingKey;
  final String name;
  final String prescription;

  /// "A1" or "A2" for an exercise of a superset: drawn before the name.
  final String? supersetLabel;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // One stop for a screen reader: the exercise and what to do.
            Focus(
              debugLabel: headingKey == null ? null : 'Selected lift heading',
              canRequestFocus: headingKey != null,
              skipTraversal: true,
              includeSemantics: headingKey != null,
              child: Semantics(
                key: headingKey,
                container: true,
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (supersetLabel == null)
                      Text(
                        name,
                        style: FsWorkoutText.exerciseName.copyWith(
                          color: colors.text,
                        ),
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: colors.accent),
                              borderRadius: BorderRadius.circular(
                                FsRadius.base,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Text(
                                supersetLabel!,
                                key: ValueKey<String>(
                                  'fs-superset-label-$supersetLabel',
                                ),
                                semanticsLabel: 'Superset $supersetLabel',
                                style: FsWorkoutText.setLabel.copyWith(
                                  color: colors.accent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              name,
                              style: FsWorkoutText.exerciseName.copyWith(
                                color: colors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 2),
                    Text(
                      prescription,
                      style: FsWorkoutText.prescription.copyWith(
                        color: colors.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// "135 lb × 5" for a loaded lift, "+25 lb × 8" for load added to a
/// bodyweight lift, "8 reps" with no weight. The prototype's `setText`.
String _setText(int reps, double? weightLb, {required bool loaded}) {
  if (weightLb != null && weightLb > 0) {
    return '${loaded ? '' : '+'}${FsNumberField.format(weightLb)} lb × $reps';
  }
  return '$reps ${reps == 1 ? 'rep' : 'reps'}';
}

/// An exercise of a session in progress: its set rows, last time's values
/// beside them, and its rest timer.
class _LiveExercise extends ConsumerWidget {
  const _LiveExercise({
    super.key,
    required this.index,
    required this.exercise,
    required this.lastTime,
    required this.target,
    required this.failedSetTarget,
    required this.needsFixing,
    this.supersetLabel,
    required this.removing,
    required this.unsaved,
    required this.onRemove,
    required this.onSwap,
    required this.notMade,
    required this.onKeep,
    required this.closed,
    required this.model,
    required this.sessionId,
    required this.sessionStartedAtUtc,
    required this.onEditNote,
    required this.track,
  });

  /// The exercise's place on the page, for the keys tests find rows by.
  final int index;

  final SessionExercise exercise;

  /// "A1" or "A2" if the exercise is one of the day's superset.
  final String? supersetLabel;

  /// What was logged the last time this movement was done, if ever.
  final LastTime? lastTime;

  final _WorkoutTarget? target;
  final _WorkoutTarget? failedSetTarget;
  final Set<String> needsFixing;

  /// The rows being removed, by set id: they take no typing.
  final Set<String> removing;

  /// The changes that could not be stored, as the page names them.
  final Set<String> unsaved;

  /// Called with a row he tapped Remove on.
  final void Function(SessionExercise exercise, SessionSet set) onRemove;

  /// Opens the list of lifts he can do in place of this one. Null where
  /// "Alt" is not offered.
  final VoidCallback? onSwap;

  /// The lift he picked in this one's place, if it was not put there and he
  /// has not said that he keeps this one.
  final String? notMade;

  /// He keeps this lift.
  final VoidCallback onKeep;

  /// True while the workout is being finished, or another lift is on its
  /// way into this one's place: the set boxes, the tick,
  /// "Add set", "Remove" and "Alt" take nothing.
  final bool closed;

  final WorkoutViewModel model;

  /// The id of the workout these rows were drawn for.
  final String sessionId;

  final DateTime sessionStartedAtUtc;

  final ValueChanged<LiftNote?> onEditNote;

  /// Follows one write, named by what it changes.
  final void Function(String change, Future<bool> Function() start) track;

  /// Whether Remove is offered for [set]: a row he added, with nothing
  /// entered in it as the store holds it, nothing he typed in it still
  /// unsaved, and not being removed already. The store checks the first
  /// two again when its turn comes.
  bool _offersRemove(SessionSet set) =>
      exercise.canRemove(set) &&
      !removing.contains(set.id) &&
      !_unsavedIn(unsaved, set);

  GlobalKey? _setMarker(String id) {
    if (failedSetTarget?.id == id) return failedSetTarget?.label;
    if (target?.destination == _Destination.set && target?.id == id) {
      return target?.label;
    }
    return null;
  }

  _FailedSet? _setFailure(String id) =>
      failedSetTarget?.id == id ? failedSetTarget?.failure : null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FsColors.of(context);
    final loaded = exercise.weightMode == WeightMode.required;
    final last = exercise.measure == SetMeasure.reps ? lastTime : null;
    final noteStore = ref.watch(localStoreProvider);
    final noteProvider = workoutLiftNoteProvider(exercise.movementId);
    final note = ref.watch(noteProvider);
    final orderProvider = workoutLiftNoteOrderProvider(sessionId);
    final storedOrder = ref.watch(orderProvider);
    // The keyed row can survive a swap, a cleared note or another failed
    // load. A retained action belongs only to the reads that drew it.
    bool currentNoteAction() {
      if (!context.mounted ||
          !identical(context.widget, this) ||
          closed ||
          !TickerMode.valuesOf(context).enabled ||
          ModalRoute.isCurrentOf(context) != true ||
          ModalRoute.isCurrentOf(Navigator.of(context).context) == false ||
          !identical(noteStore, ref.read(localStoreProvider)) ||
          !identical(storedOrder, ref.read(orderProvider))) {
        return false;
      }
      // Saving a different lift can repeat the same read without redrawing
      // this row. A fresh stream wrapper is safe only for the exact same
      // revision (including no note). A clear leaves a new revision.
      final latest = ref.read(noteProvider);
      if (!identical(note, latest) &&
          (note.isLoading ||
              latest.isLoading ||
              note.hasError ||
              latest.hasError ||
              !note.hasValue ||
              !latest.hasValue ||
              !identical(note.value, latest.value))) {
        return false;
      }
      final session = ref
          .read(workoutViewModelProvider(model.key))
          .value
          ?.session;
      return session != null &&
          !session.finished &&
          session.id == sessionId &&
          session.ownerId == noteStore.ownerId &&
          session.startedAtUtc == sessionStartedAtUtc &&
          index < session.exercises.length &&
          session.exercises[index].id == exercise.id &&
          session.exercises[index].movementId == exercise.movementId;
    }

    // The stored order is never before the start, so until it is read the
    // start can only hide a note, never show one this workout may not have.
    final noteOrder =
        (storedOrder.isLoading ? null : storedOrder.asData?.value) ??
        sessionStartedAtUtc.millisecondsSinceEpoch;
    // A cleared revision has no words to show, but it still decides whether
    // this workout may write.
    final revision = note.isLoading ? null : note.asData?.value;
    final stored = revision == null || revision.cleared ? null : revision;
    final editable = stored?.sessionId == sessionId ? stored : null;
    final previous =
        stored != null &&
            editable == null &&
            stored.sessionStartedAtUtcMs < noteOrder
        ? stored.body.value
        : null;

    return _ExerciseFrame(
      headingKey:
          target?.destination == _Destination.lift && target?.id == exercise.id
          ? target?.label
          : null,
      name: exercise.name,
      prescription: exercise.prescription,
      supersetLabel: supersetLabel,
      children: <Widget>[
        if (notMade != null) ...<Widget>[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              '$notMade did not save. This is still ${exercise.name}.',
              key: ValueKey<String>('fs-swap-not-made-$index'),
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
          ),
          const SizedBox(height: 6),
          _Closed(
            closed: closed,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FsButton.mini(
                key: ValueKey<String>('fs-swap-keep-lift-$index'),
                label: 'Keep this lift',
                semanticLabel: 'Keep ${exercise.name}',
                onPressed: onKeep,
              ),
            ),
          ),
        ],
        if ((last != null && last.sets.isNotEmpty) ||
            previous != null) ...<Widget>[
          const SizedBox(height: 6),
          _LastTimeLine(
            last: last,
            note: previous,
            name: exercise.name,
            loaded: loaded,
          ),
        ],
        if (exercise.weightMode == WeightMode.optional &&
            exercise.measure == SetMeasure.reps) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Bodyweight lift. Leave the + box empty unless you add weight '
            'with a belt, vest or plate, and enter only that added weight, '
            'never your body weight.',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
        if (exercise.measure == SetMeasure.tick)
          _Closed(
            closed: closed,
            child: _TickRow(
              failure: _setFailure(exercise.sets.first.id),
              marker: failedSetTarget?.id == exercise.sets.first.id
                  ? failedSetTarget?.label
                  : null,
              index: index,
              exercise: exercise,
              onChanged: (bool ticked) => track(
                _tickChange(exercise.sets.first),
                () => model.setTicked(
                  exercise.sets.first.id,
                  ticked: ticked,
                  sessionId: sessionId,
                ),
              ),
            ),
          )
        else ...<Widget>[
          for (var i = 0; i < exercise.sets.length; i++) ...<Widget>[
            // Keyed by the set, as the Remove under it is, and so are the
            // boxes in it: a row then keeps its boxes, and the keyboard he
            // has open in one, when a Remove above it comes or goes or the
            // exercise moves to another place.
            _Closed(
              key: ValueKey<String>('fs-set-row-${exercise.sets[i].id}'),
              closed: closed,
              child: _BeingRemoved(
                // A row on its way out is drawn faded, and takes no tap, no
                // keyboard focus and no screen-reader action.
                removing: removing.contains(exercise.sets[i].id),
                child: _SetRow(
                  failure: _setFailure(exercise.sets[i].id),
                  marker: _setMarker(exercise.sets[i].id),
                  exerciseIndex: index,
                  setIndex: i,
                  exercise: exercise,
                  set: exercise.sets[i],
                  previous: exercise.sets[i].isWarmUp
                      ? null
                      : last?.at(exercise.sets[i].position),
                  needsFixing: needsFixing.contains(exercise.sets[i].id),
                  onReps: (double? reps) => track(
                    _repsChange(exercise.sets[i]),
                    () => model.setReps(
                      exercise.sets[i].id,
                      reps?.round(),
                      sessionId: sessionId,
                    ),
                  ),
                  onWeight: (double? weight) => track(
                    _weightChange(exercise.sets[i]),
                    () => model.setWeight(
                      exercise.sets[i].id,
                      weight,
                      sessionId: sessionId,
                    ),
                  ),
                ),
              ),
            ),
            if (_offersRemove(exercise.sets[i]))
              _Closed(
                key: ValueKey<String>('fs-set-remove-${exercise.sets[i].id}'),
                closed: closed,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: FsButton.mini(
                      key: ValueKey<String>('fs-remove-set-$index-$i'),
                      label: 'Remove',
                      semanticLabel:
                          'Remove ${exercise.labelOf(exercise.sets[i]).toLowerCase()}, which is empty',
                      onPressed: () => onRemove(exercise, exercise.sets[i]),
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 6),
          Text(
            _targetLine(exercise),
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
        // "Add set" stands where it always has; "Alt" is to its right, so
        // nothing on the page moves when it comes or goes.
        if (exercise.canAddSet ||
            exercise.canAddWarmUpSet ||
            onSwap != null) ...<Widget>[
          const SizedBox(height: 8),
          _Closed(
            closed: closed,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (exercise.canAddSet)
                    FsButton.mini(
                      key: ValueKey<String>('fs-add-set-$index'),
                      label: 'Add set',
                      semanticLabel: 'Add a set to ${exercise.name}',
                      onPressed: () => track(
                        _rowsChange(exercise),
                        () => model.addSet(exercise),
                      ),
                    ),
                  if (exercise.canAddWarmUpSet)
                    FsButton.mini(
                      key: ValueKey<String>('fs-warm-up-$index'),
                      label: 'Add warm-up',
                      semanticLabel: 'Add a warm-up set to ${exercise.name}',
                      onPressed: () => track(
                        _rowsChange(exercise),
                        () => model.addSet(exercise, warmUp: true),
                      ),
                    ),
                  if (onSwap != null)
                    FsButton.mini(
                      key: ValueKey<String>('fs-swap-$index'),
                      label: 'Alt',
                      semanticLabel: 'Alternates for ${exercise.name}',
                      onPressed: onSwap,
                    ),
                ],
              ),
            ),
          ),
        ],
        if (exercise.hasRestTimer)
          _RestBar(
            index: index,
            exercise: exercise,
            model: model,
            track: track,
            marker:
                target?.destination == _Destination.rest &&
                    target?.id == exercise.id &&
                    _canFindRest(exercise)
                ? target?.label
                : null,
          )
        else ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Superset: go straight to the next exercise, no rest.',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
        if (note.hasError || storedOrder.hasError) ...<Widget>[
          const SizedBox(height: FsSpacing.card),
          Semantics(
            container: true,
            liveRegion: true,
            label: 'The lift note could not be loaded for ${exercise.name}.',
            excludeSemantics: true,
            child: Text(
              'The lift note could not be loaded.',
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: FsButton.mini(
              label: 'Retry note',
              semanticLabel: 'Retry note for ${exercise.name}',
              onPressed: closed
                  ? null
                  : () {
                      if (!currentNoteAction()) return;
                      if (storedOrder.hasError && !storedOrder.isLoading) {
                        ref.invalidate(orderProvider);
                      }
                      if (note.hasError && !note.isLoading) {
                        ref.invalidate(noteProvider);
                      }
                    },
            ),
          ),
        ] else if (note.hasValue &&
            !note.isLoading &&
            (revision == null ||
                revision.sessionId == sessionId ||
                revision.sessionStartedAtUtcMs < noteOrder)) ...<Widget>[
          const SizedBox(height: FsSpacing.card),
          Align(
            alignment: Alignment.centerLeft,
            child: FsButton.mini(
              key: ValueKey<String>('fs-workout-lift-note-$index'),
              label: editable == null
                  ? 'Add a note for next time'
                  : 'Edit note for next time',
              semanticLabel: editable == null
                  ? 'Add a note for next time on ${exercise.name}'
                  : 'Edit note for next time on ${exercise.name}',
              onPressed: closed
                  ? null
                  : () {
                      if (currentNoteAction()) onEditNote(revision);
                    },
            ),
          ),
        ],
      ],
    );
  }

  /// "Target: 5 reps per set", "Target: 25 sec per set", or for ramp sets
  /// "Target: 5, then 3, then 1 rep, adding weight each set".
  static String _targetLine(SessionExercise exercise) {
    final targets = <String>[
      for (final set in exercise.workingSets) set.target,
    ];
    if (targets.toSet().length > 1) {
      return 'Target: ${targets.join(', then ')} '
          '${targets.last == '1' ? 'rep' : 'reps'}, adding weight each set';
    }
    return exercise.measure == SetMeasure.seconds
        ? 'Target: ${targets.first} per set'
        : 'Target: ${targets.first} reps per set';
  }
}

/// A set row from the tap on its Remove until it is gone: faded, and
/// closed to taps, to the keyboard and to a screen reader. With
/// [removing] false it is the row as it is.
class _BeingRemoved extends StatelessWidget {
  const _BeingRemoved({required this.removing, required this.child});

  final bool removing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExcludeFocus(
      excluding: removing,
      child: IgnorePointer(
        ignoring: removing,
        child: ExcludeSemantics(
          excluding: removing,
          child: Opacity(opacity: removing ? 0.4 : 1, child: child),
        ),
      ),
    );
  }
}

/// A set row, a tick, "Add set" or "Remove" that takes nothing while
/// [closed]: no tap, no keyboard, no screen-reader action. It is drawn as
/// it is; the Finish button, which is what he tapped, shows that the page
/// is busy.
class _Closed extends StatelessWidget {
  const _Closed({super.key, required this.closed, required this.child});

  final bool closed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExcludeFocus(
      excluding: closed,
      child: IgnorePointer(ignoring: closed, child: child),
    );
  }
}

/// "LAST TIME · NOV 9" and what the last working set was. The prototype's
/// `lastTimeEl`, without its weight advice, which needs ratings this build
/// step does not collect.
class _LastTimeLine extends StatelessWidget {
  const _LastTimeLine({
    required this.last,
    required this.note,
    required this.name,
    required this.loaded,
  });

  final LastTime? last;
  final String? note;

  /// The lift's name now. Where it had another that day, the line says so:
  /// a weight for a barbell is not one for two dumbbells.
  final String name;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final history = last;
    final set = history?.sets.lastOrNull;
    final weight = set?.weightLb;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.highlight, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FsLabelCaps(
                history == null
                    ? 'Last time'
                    : 'Last time · ${shortMonthAndDay(history.day)}',
                style: FsWorkoutText.statLabel,
                color: colors.textMuted,
              ),
              if (set != null)
                Text(
                  '${loaded && weight != null && weight > 0 ? '${FsNumberField.format(weight)} lb × ' : ''}'
                  '${set.reps} reps on your last working set'
                  '${history!.name == name ? '' : ', as ${history.name}'}',
                  style: FsText.bodySmall.copyWith(color: colors.text),
                ),
              if (note != null && history != null)
                FsLabelCaps(
                  'Note for next time',
                  style: FsWorkoutText.statLabel,
                  color: colors.textMuted,
                ),
              if (note case final reminder?)
                Text(
                  reminder,
                  style: FsText.bodySmall.copyWith(color: colors.text),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An unsaved field identified by set, change and write attempt, with the
/// label that Find set announces.
typedef _FailedSet = ({String id, String change, int attempt, String label});

enum _Destination { set, lift, rest }

class _WorkoutTarget {
  _WorkoutTarget(this.id, {this.destination = _Destination.set, this.failure});
  final _Destination destination;
  final _FailedSet? failure;
  final String id;
  final GlobalKey label = GlobalKey();

  bool hasExerciseIn(WorkoutSession session) => session.exercises.any(
    (exercise) =>
        exercise.id == id &&
        (destination != _Destination.rest || _canFindRest(exercise)),
  );
}

// Use the same focusable row label for Finish and Find set. The marker is
// on the semantics node that receives the native event, not its parent.
class _SetLanding extends StatelessWidget {
  const _SetLanding({
    required this.marker,
    required this.failure,
    required this.child,
  });

  final GlobalKey? marker;
  final _FailedSet? failure;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final failed = failure;
    if (marker == null) return child;
    return Focus(
      debugLabel: failed == null ? 'Selected workout set' : 'Failed set field',
      skipTraversal: true,
      child: Semantics(
        key: marker,
        container: true,
        label: failed == null ? null : '${failed.label} did not save',
        child: child,
      ),
    );
  }
}

/// One set: its number with last time's value under it, a box for reps or
/// seconds, a box for the weight where the lift takes one, and a mark that
/// fills once the set is logged. The prototype's `.setrow`.
class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.marker,
    required this.failure,
    required this.exerciseIndex,
    required this.setIndex,
    required this.exercise,
    required this.set,
    required this.previous,
    required this.needsFixing,
    required this.onReps,
    required this.onWeight,
  });

  final int exerciseIndex;
  final int setIndex;
  final SessionExercise exercise;
  final SessionSet set;

  /// The same set the last time this movement was done.
  final LastSet? previous;

  final GlobalKey? marker;
  final _FailedSet? failure;
  final bool needsFixing;
  final ValueChanged<double?> onReps;
  final ValueChanged<double?> onWeight;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final timed = exercise.measure == SetMeasure.seconds;
    final loaded = exercise.weightMode == WeightMode.required;
    final label = exercise.labelOf(set);
    final logged = exercise.isLogged(set);
    final hasReps = (set.reps ?? 0) > 0;
    final before = previous;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: _labelWidth,
            // The set's number and last time's value are one stop for a
            // screen reader; the two boxes after it name the set again.
            child: _SetLanding(
              marker: marker,
              failure: failure,
              child: Semantics(
                container: marker == null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // "SET" stays whole in this narrow column at the largest
                    // text sizes, in smaller letters (decision Workout-Q21).
                    FsWholeWords(
                      label.toUpperCase(),
                      semanticsLabel: marker == null || failure != null
                          ? label
                          : '${exercise.name}, $label',
                      style: FsWorkoutText.setLabel.copyWith(
                        color: colors.textMuted,
                      ),
                      width: _labelWidth,
                    ),
                    if (before != null)
                      Text(
                        before.weightLb != null && before.weightLb! > 0
                            ? '${loaded ? '' : '+'}'
                                  '${FsNumberField.format(before.weightLb)}'
                                  '×${before.reps}'
                            : '${before.reps}',
                        key: ValueKey<String>(
                          'fs-last-$exerciseIndex-$setIndex',
                        ),
                        semanticsLabel:
                            'Last time '
                            '${_setText(before.reps, before.weightLb, loaded: loaded)}',
                        style: FsWorkoutText.setPrevious.copyWith(
                          color: colors.highlight,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FsNumberField(
              key: ValueKey<String>('fs-reps-${set.id}'),
              place: 'fs-reps-$exerciseIndex-$setIndex',
              value: set.reps?.toDouble(),
              onChanged: onReps,
              semanticLabel: '$label ${timed ? 'seconds' : 'reps'}',
              hint: timed
                  ? 'sec'
                  : _ramp
                  ? '${set.target} ${set.target == '1' ? 'rep' : 'reps'}'
                  : 'reps',
              max: _maxReps,
              invalid:
                  failure?.change == SetChange.reps(set.id) ||
                  (needsFixing && !hasReps),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: switch (exercise.weightMode) {
              WeightMode.required => FsNumberField(
                key: ValueKey<String>('fs-weight-${set.id}'),
                place: 'fs-weight-$exerciseIndex-$setIndex',
                value: set.weightLb,
                onChanged: onWeight,
                semanticLabel: '$label weight in pounds',
                hint: 'lb',
                max: _maxWeightLb,
                decimal: true,
                invalid:
                    failure?.change == SetChange.weight(set.id) ||
                    (needsFixing && set.weightLb == null),
              ),
              WeightMode.optional => FsNumberField(
                key: ValueKey<String>('fs-weight-${set.id}'),
                place: 'fs-weight-$exerciseIndex-$setIndex',
                value: set.weightLb,
                onChanged: onWeight,
                semanticLabel:
                    '$label added weight in pounds, optional. Leave empty '
                    'for bodyweight only. Do not enter your body weight.',
                hint: '+ added',
                max: _maxAddedWeightLb,
                invalid: failure?.change == SetChange.weight(set.id),
                decimal: true,
              ),
              WeightMode.none => Text(
                'Bodyweight',
                textAlign: TextAlign.center,
                style: FsWorkoutText.fieldTag.copyWith(color: colors.textMuted),
              ),
            },
          ),
          const SizedBox(width: 6),
          Semantics(
            container: true,
            label: '$label ${logged ? 'logged' : 'not logged yet'}',
            child: _LoggedMark(
              key: ValueKey<String>('fs-logged-$exerciseIndex-$setIndex'),
              on: logged,
            ),
          ),
        ],
      ),
    );
  }

  /// The width of the column the set's label stands in.
  static const double _labelWidth = 52;

  /// Ramp sets each have their own target, shown in the empty box.
  bool get _ramp =>
      exercise.workingSets.map((SessionSet s) => s.target).toSet().length > 1;
}

/// The round mark at the right of a set row. It fills on its own once the
/// set is logged; it is not a button.
class _LoggedMark extends StatelessWidget {
  const _LoggedMark({super.key, required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? colors.accent : const Color(0x00000000),
        border: Border.all(color: on ? colors.accent : colors.hairline),
      ),
      child: FsCheckMark(
        color: on ? colors.onAccent : colors.hairline,
        size: 13,
      ),
    );
  }
}

/// An exercise with nothing to count: "Done?" and a tick.
class _TickRow extends StatelessWidget {
  const _TickRow({
    required this.index,
    required this.marker,
    required this.failure,
    required this.exercise,
    required this.onChanged,
  });

  final int index;
  final GlobalKey? marker;
  final _FailedSet? failure;
  final SessionExercise exercise;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final ticked = exercise.sets.first.ticked;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 58,
            child: _SetLanding(
              marker: marker,
              failure: failure,
              child: Text(
                'DONE?',
                semanticsLabel: 'Done?',
                style: FsWorkoutText.setLabel.copyWith(color: colors.textMuted),
              ),
            ),
          ),
          Semantics(
            button: true,
            toggled: ticked,
            label: 'Mark ${exercise.name} done',
            excludeSemantics: true,
            onTap: () => onChanged(!ticked),
            child: Material(
              key: ValueKey<String>('fs-tick-$index'),
              color: ticked ? colors.accent : const Color(0x00000000),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FsRadius.base),
                side: BorderSide(
                  color: failure != null
                      ? colors.danger
                      : ticked
                      ? colors.accent
                      : colors.hairline,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(!ticked),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: FsCheckMark(
                      color: ticked ? colors.onAccent : colors.textMuted,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _canFindRest(SessionExercise exercise) =>
    exercise.hasRestTimer &&
    (exercise.restEndsAtUtc != null || exercise.restPausedSeconds != null);

/// The picker reads the same stored timer as the rest controls. Only this
/// button ticks. Its identity stays put when the countdown reaches zero.
class _FindRest extends StatelessWidget {
  const _FindRest({
    required this.exercise,
    required this.number,
    required this.onPressed,
  });

  final SessionExercise exercise;
  final int number;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _EverySecond(
      running: exercise.restEndsAtUtc != null,
      until: exercise.restEndsAtUtc,
      builder: (context, now) {
        final rest = exercise.restAt(now.toUtc());
        final time = minutesAndSeconds(rest.left);
        final seconds = rest.left == 1 ? '1 second' : '${rest.left} seconds';
        final (label, state) = rest.over
            ? ('Rest • GO', 'Rest is over')
            : rest.paused
            ? ('Paused $time', 'Paused at $seconds')
            : ('Rest $time', '$seconds remaining');
        return FsButton.mini(
          key: ValueKey('fs-jump-rest-${exercise.id}'),
          label: label,
          semanticLabel:
              'Open rest timer for ${exercise.name}, lift $number. $state',
          onPressed: onPressed,
        );
      },
    );
  }
}

/// The rest timer under an exercise: the time left, 15 seconds less or
/// more, start or pause, and reset. The prototype's `restBar`.
///
/// The time is worked out from the instant stored when the timer was
/// started, so it is right after the app was closed and opened again. It
/// makes no sound in this build step.
class _RestBar extends StatelessWidget {
  const _RestBar({
    required this.marker,
    required this.index,
    required this.exercise,
    required this.model,
    required this.track,
  });

  final int index;
  final SessionExercise exercise;
  final WorkoutViewModel model;
  final void Function(String change, Future<bool> Function() start) track;

  final GlobalKey? marker;
  Widget _timerLabel(RestState rest, Widget child) {
    if (marker == null) return child;
    final value = rest.over
        ? 'Rest is over'
        : rest.paused
        ? 'Rest paused, ${rest.left} seconds'
        : 'Rest, ${rest.left} seconds';
    return Focus(
      debugLabel: 'Selected rest timer',
      skipTraversal: true,
      child: Semantics(
        key: marker,
        container: true,
        excludeSemantics: true,
        label: '${exercise.name}, lift ${index + 1}. $value',
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    // Every button writes the timer whole, so they are one change.
    final change = _restChange(exercise);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _EverySecond(
            running: exercise.restEndsAtUtc != null,
            until: exercise.restEndsAtUtc,
            builder: (BuildContext context, DateTime now) {
              final rest = exercise.restAt(now.toUtc());
              final time = rest.over ? 'GO' : minutesAndSeconds(rest.left);
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _timerLabel(
                    rest,
                    MergeSemantics(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          FsLabelCaps(
                            'Rest',
                            style: FsText.stat,
                            color: colors.textMuted,
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 46),
                            child: Text(
                              time,
                              key: ValueKey<String>('fs-rest-time-$index'),
                              semanticsLabel: rest.over
                                  ? 'Rest is over'
                                  : '${rest.left} seconds',
                              style: FsWorkoutText.restTime.copyWith(
                                color: rest.over
                                    ? colors.danger
                                    : rest.running
                                    ? colors.accent
                                    : colors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-less-$index'),
                    label: '−15',
                    semanticLabel: 'Subtract 15 seconds',
                    onPressed: () => track(
                      change,
                      () => model.adjustRest(exercise, -restStepSeconds),
                    ),
                  ),
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-more-$index'),
                    label: '+15',
                    semanticLabel: 'Add 15 seconds',
                    onPressed: () => track(
                      change,
                      () => model.adjustRest(exercise, restStepSeconds),
                    ),
                  ),
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-go-$index'),
                    label: rest.running
                        ? 'Pause'
                        : rest.paused
                        ? 'Resume'
                        : 'Start',
                    semanticLabel: rest.running
                        ? 'Pause the rest timer'
                        : rest.paused
                        ? 'Resume the rest timer'
                        : 'Start the rest timer',
                    selected: rest.running,
                    onPressed: () => track(
                      change,
                      () => rest.running
                          ? model.pauseRest(exercise)
                          : model.startRest(exercise),
                    ),
                  ),
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-reset-$index'),
                    label: 'Reset',
                    semanticLabel: 'Reset the rest timer',
                    onPressed: () =>
                        track(change, () => model.resetRest(exercise)),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
