import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/local_store.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_chevron_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_number_field.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../domain/exercise_choice.dart';
import '../domain/prescription.dart';
import '../domain/workout_session.dart';
import 'store_bound_workout_route.dart';
import 'workout_view_model.dart' show ExerciseAdd, ownNameTooLongNotice;

/// What the sheet says until the app can check an exercise against what he
/// said he cannot do (FNS-007 leaves that to a feature of its own).
const String addedExerciseNotCheckedNotice =
    'An exercise you add is not checked against any injury or limit. '
    'Choose one you can do safely.';

/// What the sheet says when the exercise could not be stored.
const String addExerciseFailedNotice = 'That did not save. Try again.';

/// What the sheet says when the store was reached and did not take the
/// exercise: it is in the workout already, or the workout was finished.
const String addExerciseRefusedNotice =
    'This exercise was not added. It is in this workout already, or the '
    'workout is finished.';

/// The most reps he can ask of one set: the largest number a set's own
/// reps box takes.
const int maxAddedReps = 999;

/// Stores the exercise he picked. Completes with what became of it.
typedef AddExercise =
    Future<ExerciseAdd> Function({
      required ExerciseChoice choice,
      required int sets,
      required int reps,
      required int restSeconds,
    });

/// Opens the sheet over the whole app, tab bar included. It closes itself
/// once the exercise is stored.
Future<void> showAddExerciseSheet(
  BuildContext context, {
  required LocalStore store,
  required List<ExerciseChoice>? choices,
  required AddExercise onAdd,
  Set<String>? privateIds,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (BuildContext context) => StoreBoundWorkoutRoute(
      store: store,
      child: AddExerciseSheet(
        choices: choices,
        onAdd:
            ({
              required choice,
              required sets,
              required reps,
              required restSeconds,
            }) async {
              if (!context.mounted ||
                  ModalRoute.of(context)?.isCurrent != true) {
                return ExerciseAdd.refused;
              }
              return onAdd(
                choice: choice,
                sets: sets,
                reps: reps,
                restSeconds: restSeconds,
              );
            },
        privateIds: privateIds,
      ),
    ),
  ),
);

/// The list of the movement library with a search box over it, then three
/// boxes for the exercise he picks: sets, reps and rest. A private workout
/// also accepts an exercise typed by name.
class AddExerciseSheet extends StatefulWidget {
  const AddExerciseSheet({
    super.key,
    required this.choices,
    required this.onAdd,
    this.privateIds,
  });

  /// Null when the library list could not be loaded for a private workout.
  final List<ExerciseChoice>? choices;
  final AddExercise onAdd;

  /// Only an own workout accepts a private movement.
  final Set<String>? privateIds;

  @override
  State<AddExerciseSheet> createState() => _AddExerciseSheetState();
}

class _AddExerciseSheetState extends State<AddExerciseSheet> {
  final TextEditingController _search = TextEditingController();
  final _results = GlobalKey();
  final _resultsFocus = FocusNode(debugLabel: 'Exercise Search result');

  /// How far down the list he was when he picked an exercise, so "Back"
  /// returns him there.
  double _listOffset = 0;

  late ScrollController _list = ScrollController();

  /// The exercise he picked, or null while the list is open.
  ExerciseChoice? _picked;

  /// The choice whose form he just left, including its load mode.
  ExerciseChoice? _last;

  // The prototype's starting values.
  int? _sets = 3;
  int? _reps = 10;
  int? _rest = defaultRestSeconds;

  /// True once he has tapped "Add to workout" with a number missing or out
  /// of range: the boxes to put right are outlined from then on.
  bool _checked = false;

  /// True while the exercise is on its way to the store. The sheet stays
  /// open until the answer is there, so a save that fails is never missed.
  bool _busy = false;

  String? _notice;

  @override
  void dispose() {
    _search.dispose();
    _resultsFocus.dispose();
    _list.dispose();
    super.dispose();
  }

  bool get _setsOk => _sets != null && _sets! >= 1 && _sets! <= maxSets;
  bool get _repsOk => _reps != null && _reps! >= 1 && _reps! <= maxAddedReps;
  bool get _restOk =>
      _rest != null && _rest! >= minRestSeconds && _rest! <= maxRestSeconds;

  void _pick(ExerciseChoice choice) {
    FocusManager.instance.primaryFocus?.unfocus();
    _listOffset = _list.hasClients ? _list.offset : 0;
    setState(() {
      // Another exercise starts from the same numbers as the first one did;
      // the one he comes back to keeps what he set for it.
      if (_last?.movementId != choice.movementId) {
        _sets = 3;
        _reps = 10;
        _rest = defaultRestSeconds;
      }
      _picked = choice;
      _notice = null;
      _checked = false;
    });
  }

  void _backToList() {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _list.dispose();
    _list = ScrollController(initialScrollOffset: _listOffset);
    setState(() {
      _last = _picked;
      _picked = null;
      _notice = null;
    });
  }

  Future<void> _add() async {
    final picked = _picked;
    if (!mounted ||
        _busy ||
        picked == null ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_setsOk || !_repsOk || !_restOk) {
      setState(() {
        _checked = true;
        _notice = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    ExerciseAdd outcome;
    try {
      outcome = await widget.onAdd(
        choice: picked,
        sets: _sets!,
        reps: _reps!,
        restSeconds: _rest!,
      );
    } catch (_) {
      // Whatever went wrong, he is never left on a sheet that takes nothing.
      outcome = ExerciseAdd.failed;
    }
    if (!mounted) return;
    if (outcome == ExerciseAdd.added) {
      final route = ModalRoute.of(context);
      if (route?.isCurrent == true) {
        Navigator.of(context).pop();
      } else if (route != null && route.isActive) {
        route.navigator?.removeRoute(route);
      }
      return;
    }
    setState(() {
      _busy = false;
      _notice = outcome == ExerciseAdd.failed
          ? addExerciseFailedNotice
          : addExerciseRefusedNotice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final picked = _picked;
    return PopScope(
      // Android's back goes from the boxes to the list, and from the list
      // out. While the exercise is being stored it does nothing.
      canPop: picked == null,
      onPopInvokedWithResult: (bool didPop, void _) {
        if (!didPop) _backToList();
      },
      // The sheet covers the shell's dark header, so in the light
      // appearance the phone's clock and icons have to be dark here.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: Scaffold(
          key: const ValueKey<String>('fs-add-exercise-sheet'),
          backgroundColor: colors.background,
          body: SafeArea(child: picked == null ? _listView() : _form(picked)),
        ),
      ),
    );
  }

  void _showResults(String query) {
    if (query.trim().isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _picked != null ||
          _search.text != query ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      final result = _results.currentContext;
      if (result == null) return;
      Scrollable.ensureVisible(result);
      final action = _resultsFocus.traversalDescendants.firstOrNull;
      (action ?? _resultsFocus).requestFocus();
    });
  }

  Widget _resultAnchor(Widget child) => Focus(
    key: _results,
    focusNode: _resultsFocus,
    skipTraversal: true,
    includeSemantics: false,
    child: child,
  );

  Widget _libraryRow(ExerciseChoice choice, {bool exact = false}) {
    final detail = choice.inWorkout ? 'In this workout already' : choice.detail;
    return FsChevronRow(
      key: ValueKey<String>('fs-choice-${choice.movementId}'),
      title: choice.name,
      subtitle: exact
          ? ['Library exercise', if (detail.isNotEmpty) detail].join(' · ')
          : detail,
      mark: choice.inWorkout ? FsRowMark.none : FsRowMark.chevron,
      emphasis: FsRowEmphasis.plain,
      dim: choice.inWorkout,
      onTap: choice.inWorkout ? null : () => _pick(choice),
    );
  }

  Widget _listView() {
    final colors = FsColors.of(context);
    final name = cleanWorkoutName(_search.text);
    final tooLong =
        widget.privateIds != null && name.runes.length > ownNameLimit;
    final ids = widget.privateIds;
    final customId = privateMovementId(name);
    final custom = ids != null && name.isNotEmpty && !tooLong
        ? ExerciseChoice(
            movementId: customId,
            name: name,
            detail: 'Private exercise',
            weightMode: _last?.movementId == customId
                ? _last!.weightMode
                : WeightMode.required,
            inWorkout: ids.contains(customId),
          )
        : null;
    final found = ExerciseChoice.matching(
      widget.choices ?? const <ExerciseChoice>[],
      _search.text,
    );
    final display = <ExerciseChoice>[];
    final canonical = <ExerciseChoice>[];
    final compact = <ExerciseChoice>[];
    final remaining = <ExerciseChoice>[];
    for (final choice in found) {
      if (ids != null && choice.matchesDisplayNameExactly(name)) {
        display.add(choice);
      } else if (ids != null && choice.matchesNameExactly(name)) {
        canonical.add(choice);
      } else if (ids != null && choice.matchesCompactName(name)) {
        compact.add(choice);
      } else {
        remaining.add(choice);
      }
    }
    final exact = [...display, ...canonical, ...compact];
    final rows = [...exact, if (custom != null) custom, ...remaining];
    final first = name.isEmpty
        ? null
        : rows.where((choice) => !choice.inWorkout).firstOrNull ??
              rows.firstOrNull;
    final anchorIndex = first == null ? -1 : remaining.indexOf(first);
    Widget anchor(ExerciseChoice choice, Widget child) =>
        identical(choice, first) ? _resultAnchor(child) : child;

    // The title and the search box scroll with the list, so that at the
    // largest text size there is room for the list itself.
    return CustomScrollView(
      key: const ValueKey<String>('fs-add-exercise-list'),
      controller: _list,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            20,
            FsSpacing.page,
            12,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FsButton.mini(
                    key: const ValueKey<String>('fs-add-exercise-close'),
                    label: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(height: 14),
                const _Title('Add exercise'),
                const SizedBox(height: 10),
                const _NotChecked(),
                const SizedBox(height: 14),
                _SearchBox(
                  controller: _search,
                  errorText: tooLong ? ownNameTooLongNotice : null,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _showResults,
                ),
                if (exact.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (final choice in exact)
                    anchor(choice, _libraryRow(choice, exact: true)),
                ],
                if (ids != null) ...[
                  const SizedBox(height: 10),
                  if (widget.choices == null) ...[
                    Text(
                      'The library list is unavailable. You can still type a name.',
                      style: FsText.bodySmall.copyWith(color: colors.text),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    'Type a name to add your own exercise. It stays on this phone and has no instructions or restriction checks.',
                    style: FsText.bodySmall.copyWith(color: colors.textMuted),
                  ),
                  if (custom != null)
                    anchor(
                      custom,
                      FsChevronRow(
                        key: const ValueKey<String>('fs-add-typed'),
                        title: name,
                        subtitle: custom.inWorkout
                            ? 'Private exercise · Already in this workout'
                            : 'Private exercise · Choose load or bodyweight',
                        mark: custom.inWorkout
                            ? FsRowMark.none
                            : FsRowMark.chevron,
                        onTap: custom.inWorkout ? null : () => _pick(custom),
                      ),
                    ),
                ],
                if (found.isEmpty && widget.privateIds == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _resultAnchor(
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'No exercise found. Try another word, such as a '
                          'muscle.',
                          key: const ValueKey<String>('fs-add-exercise-none'),
                          style: FsText.body.copyWith(color: colors.textMuted),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            0,
            FsSpacing.page,
            FsSpacing.pageBottom,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (anchorIndex > 0)
                SliverList.builder(
                  itemCount: anchorIndex,
                  itemBuilder: (context, i) => _libraryRow(remaining[i]),
                ),
              if (anchorIndex >= 0)
                SliverToBoxAdapter(
                  child: _resultAnchor(_libraryRow(remaining[anchorIndex])),
                ),
              SliverList.builder(
                itemCount: remaining.length - anchorIndex - 1,
                itemBuilder: (context, i) =>
                    _libraryRow(remaining[anchorIndex + i + 1]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _form(ExerciseChoice picked) {
    final colors = FsColors.of(context);
    final notice = _notice;
    return SingleChildScrollView(
      key: const ValueKey<String>('fs-add-exercise-form'),
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        20,
        FsSpacing.page,
        FsSpacing.pageBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FsButton.mini(
              key: const ValueKey<String>('fs-add-exercise-back'),
              label: '‹ Back',
              semanticLabel: 'Back to the list',
              onPressed: _busy ? null : _backToList,
            ),
          ),
          const SizedBox(height: 14),
          _Title(picked.name),
          if (picked.detail.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              picked.detail,
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
          ],
          const SizedBox(height: 10),
          const _NotChecked(),
          // Nothing can be changed while it is being stored: what he sees
          // is what is added.
          ExcludeFocus(
            excluding: _busy,
            child: IgnorePointer(
              ignoring: _busy,
              child: ExcludeSemantics(
                excluding: _busy,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (picked.movementId.startsWith('own:')) ...[
                      const SizedBox(height: 12),
                      Text(
                        picked.weightMode == WeightMode.required
                            ? 'Loaded exercise · Enter the weight you lift.'
                            : 'Bodyweight exercise · Enter only extra weight.',
                        style: FsText.body.copyWith(color: colors.text),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FsButton.mini(
                          key: const ValueKey<String>('fs-typed-load'),
                          label: picked.weightMode == WeightMode.required
                              ? 'Use bodyweight'
                              : 'Use a load',
                          onPressed: () => setState(
                            () => _picked = ExerciseChoice(
                              movementId: picked.movementId,
                              name: picked.name,
                              detail: picked.detail,
                              weightMode:
                                  picked.weightMode == WeightMode.required
                                  ? WeightMode.optional
                                  : WeightMode.required,
                              inWorkout: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                    _NumberBox(
                      fieldKey: 'fs-add-exercise-sets',
                      label: 'Sets',
                      hint: 'sets',
                      value: _sets,
                      problem: _checked && !_setsOk
                          ? 'Enter 1 to $maxSets sets.'
                          : null,
                      onChanged: (int? v) => setState(() => _sets = v),
                    ),
                    _NumberBox(
                      fieldKey: 'fs-add-exercise-reps',
                      label: 'Reps per set',
                      hint: 'reps',
                      value: _reps,
                      problem: _checked && !_repsOk
                          ? 'Enter at least 1 rep.'
                          : null,
                      onChanged: (int? v) => setState(() => _reps = v),
                    ),
                    _NumberBox(
                      fieldKey: 'fs-add-exercise-rest',
                      label: 'Rest in seconds',
                      hint: 'sec',
                      value: _rest,
                      problem: _checked && !_restOk
                          ? 'Enter $minRestSeconds to $maxRestSeconds seconds.'
                          : null,
                      onChanged: (int? v) => setState(() => _rest = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (notice != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  notice,
                  key: const ValueKey<String>('fs-add-exercise-notice'),
                  style: FsText.body.copyWith(color: colors.danger),
                ),
              ),
            ),
          const SizedBox(height: 18),
          FsButton(
            key: const ValueKey<String>('fs-add-exercise-add'),
            label: 'Add to workout',
            onPressed: _busy ? null : _add,
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text.toUpperCase(),
      semanticsLabel: text,
      style: FsWorkoutText.dialogTitle.copyWith(
        color: FsColors.of(context).text,
      ),
    ),
  );
}

class _NotChecked extends StatelessWidget {
  const _NotChecked();

  @override
  Widget build(BuildContext context) => Text(
    addedExerciseNotCheckedNotice,
    style: FsText.bodySmall.copyWith(color: FsColors.of(context).textMuted),
  );
}

/// A label over a number box, and under it what is wrong with the number.
class _NumberBox extends StatelessWidget {
  const _NumberBox({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.value,
    required this.problem,
    required this.onChanged,
  });

  final String fieldKey;
  final String label;
  final String hint;
  final int? value;
  final String? problem;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The box says its own name to a screen reader.
          ExcludeSemantics(
            child: FsLabelCaps(
              label,
              style: FsText.stat,
              color: colors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          FsNumberField(
            key: ValueKey<String>(fieldKey),
            value: value?.toDouble(),
            onChanged: (double? v) => onChanged(v?.round()),
            semanticLabel: label,
            hint: hint,
            // Three digits, as the box takes. A number out of range is said
            // under the box, never changed for him without a word.
            max: 999,
            invalid: problem != null,
          ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  problem!,
                  key: ValueKey<String>('$fieldKey-problem'),
                  style: FsText.bodySmall.copyWith(color: colors.danger),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    this.errorText,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(FsRadius.base),
      borderSide: BorderSide(color: color, width: width),
    );
    return Semantics(
      label: 'Search exercises',
      child: TextField(
        key: const ValueKey<String>('fs-add-exercise-search'),
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        enableSuggestions: false,
        style: FsText.body.copyWith(color: colors.text),
        cursorColor: colors.accent,
        decoration: InputDecoration(
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear exercise search',
                  icon: Icon(Icons.clear, color: colors.text),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          // Drawn only: a screen reader has the box's name.
          hint: ExcludeSemantics(
            child: Text(
              'Search',
              style: FsText.body.copyWith(color: colors.textMuted),
            ),
          ),
          filled: true,
          fillColor: colors.surfaceRaised,
          contentPadding: const EdgeInsets.all(FsSpacing.card),
          border: border(colors.hairline, 1),
          enabledBorder: border(colors.hairline, 1),
          focusedBorder: border(colors.accent, 1.5),
          errorText: errorText,
          errorMaxLines: 4,
        ),
      ),
    );
  }
}
