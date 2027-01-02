import 'dart:async';

import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform, kIsWeb, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderProxyBox, RenderSliverMultiBoxAdaptor;
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, FocusSemanticEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../core/time_text.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_chevron_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_marks.dart';
import '../../../design/fs_number_field.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../../../design/fs_whole_words.dart';
import '../../journal/presentation/journal_entry_page.dart' show AboutWorkout;
import '../../journal/presentation/journal_view_model.dart'
    show journalDurableProvider, journalHasEntryProvider;
import '../../journal/presentation/write_it_down.dart' show WriteItDownText;
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../application/rest_alert_keeper.dart';
import '../data/coach_brief.dart';
import '../data/workout_alternates.dart';
import '../data/workout_library.dart';
import '../domain/exercise_choice.dart';
import '../domain/exercise_order.dart';
import '../domain/prescription.dart';
import '../domain/workout_session.dart';
import 'add_exercise_sheet.dart';
import 'train_view_model.dart'
    show discardedSessionsProvider, workoutBeingDiscardedProvider;
import '../domain/workout_swap.dart';
import 'gym_basics_sheet.dart' show WorkoutBriefButton, showWorkoutBrief;
import 'swap_dialog.dart';
import 'workout_prayer_dialog.dart';
import 'workout_save_barrier.dart';
import 'workout_view_model.dart';

part 'workout_page_layout.dart';
part 'workout_exercises.dart';

/// What the page says when midnight passed between opening it and tapping
/// Start: the session of the day on screen can no longer be started.
const String workoutNewDayNotice =
    'It is a new day. Open today’s workout from Train.';

/// What the page says when a change could not be stored.
const String workoutSaveFailedNotice = 'That did not save. Try again.';

const String _workoutLoadFailed = 'This workout could not be loaded.';

/// What the page says above the small start button on the optional fourth
/// day while it is off (record `2026-12-05-rest-day-activity`, choice A).
const String workoutRestDayNotice =
    'Rest day. This workout is optional, and it does not check the '
    'Workout box.';

/// What the page says, quietly, while a workout is in progress and the
/// phone does not allow the rest timer's alert: he was asked once and said
/// no, or turned the app's notifications off. The timer itself works as
/// it always has. The app does not ask again; this line is where he
/// learns it, and how to change it.
const String restAlertsOffNotice =
    'Rest alerts are off. To be alerted when a rest is over, turn on '
    'notifications for this app in the phone’s settings.';

/// What the page says, as quietly, while a workout is in progress and the
/// phone allows the rest timer's alert but not on time: on Android 14 and
/// later that is a setting of the phone, "Alarms & reminders", which is
/// off until he switches it on. The app never asks for it; this line says
/// what he gets without it, and the button under it opens the setting.
const String restAlertsLateNotice =
    'Rest alerts can come late while the phone is locked. To be alerted '
    'on time, allow alarms and reminders for this app.';

/// The button under [restAlertsLateNotice]: the name of the phone's own
/// setting, which it opens.
const String restAlertsOnTimeSetting = 'Alarms & reminders';

/// The one button of a finished workout's summary.
const String writeAboutWorkout = 'Write about this workout';

/// The names the page keeps a change by while it is not stored. A set's
/// and an exercise's ids are in theirs, so each is told apart.
const String _startChange = 'start';
const String _finishChange = finishChange;

String _repsChange(SessionSet set) => SetChange.reps(set.id);
String _weightChange(SessionSet set) => SetChange.weight(set.id);
String _tickChange(SessionSet set) => SetChange.tick(set.id);
String _restChange(SessionExercise exercise) => 'rest:${exercise.id}';

/// The rows of "Go to lift" under an optional search by name or by exact
/// lift number. What is typed lives only as long as the dialog does.
class _LiftSearch extends StatefulWidget {
  const _LiftSearch({
    required this.lifts,
    required this.canInteract,
    required this.canSelect,
    required this.rowBuilder,
  });

  final List<SessionExercise> lifts;
  final bool Function() canInteract;
  final bool Function(String id, bool unfinishedOnly) canSelect;

  /// The row of the lift at this index of [lifts], filtered or not.
  final Widget Function(int index, bool Function() stillVisible) rowBuilder;

  @override
  State<_LiftSearch> createState() => _LiftSearchState();
}

class _LiftSearchState extends State<_LiftSearch> {
  final TextEditingController _search = TextEditingController();
  bool _unfinishedOnly = false;

  bool get _active =>
      mounted &&
      ModalRoute.isCurrentOf(context) == true &&
      widget.canInteract();

  bool _matches(SessionExercise lift, int index) {
    final query = _search.text.trim().toLowerCase();
    final searched =
        query.isEmpty ||
        query == '${index + 1}' ||
        lift.name.toLowerCase().contains(query);
    return searched &&
        (!_unfinishedOnly || lift.sets.any((set) => !lift.isLogged(set)));
  }

  bool _canSelect(String id) {
    if (!_active) return false;
    final index = widget.lifts.indexWhere((lift) => lift.id == id);
    return index >= 0 &&
        _matches(widget.lifts[index], index) &&
        widget.canSelect(id, _unfinishedOnly);
  }

  Widget _row(int index) {
    final id = widget.lifts[index].id;
    return widget.rowBuilder(index, () => _canSelect(id));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final style = FsText.bodySmall.copyWith(color: colors.text);
    // The chip's built-in check takes the label's full height as its width.
    // With wrapped text that leaves too little room for the words.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final label = Text(
      'Unfinished only',
      softWrap: true,
      maxLines: 3,
      overflow: TextOverflow.clip,
      style: _unfinishedOnly ? style.copyWith(color: colors.onAccent) : style,
    );
    final query = _search.text.trim().toLowerCase();
    final matches = <int>[
      for (var i = 0; i < widget.lifts.length; i++)
        if (_matches(widget.lifts[i], i)) i,
    ];
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(FsRadius.base),
      borderSide: BorderSide(color: color, width: width),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: 8),
        // The label stands above the field, where large text can wrap it.
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('Search by name or lift number', style: style),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey<String>('fs-lift-search'),
                controller: _search,
                style: style,
                cursorColor: colors.accent,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                autofillHints: null,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: colors.surface,
                  enabledBorder: border(colors.hairline, 1),
                  focusedBorder: border(colors.accent, 2),
                ),
                onChanged: (_) {
                  if (_active) setState(() {});
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilterChip(
            key: const ValueKey<String>('fs-lift-unfinished'),
            showCheckmark: !large,
            label: large && _unfinishedOnly
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FsCheckMark(color: colors.onAccent, size: 20),
                      const SizedBox(width: 4),
                      Flexible(child: label),
                    ],
                  )
                : label,
            selectedColor: colors.accent,
            checkmarkColor: colors.onAccent,
            selected: _unfinishedOnly,
            onSelected: (value) {
              if (_active) setState(() => _unfinishedOnly = value);
            },
          ),
        ),
        if (_search.text.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FsButton.ghost(
              key: const ValueKey<String>('fs-lift-search-clear'),
              label: 'Clear search',
              onPressed: () {
                if (_active) setState(_search.clear);
              },
            ),
          ),
        const SizedBox(height: 8),
        if (matches.isEmpty && (query.isNotEmpty || _unfinishedOnly))
          Semantics(
            liveRegion: true,
            child: Text(
              _unfinishedOnly
                  ? query.isEmpty
                        ? 'All lifts are logged.'
                        : 'No unfinished lifts match. Clear the search or show all lifts.'
                  : 'No lifts match. Clear the search to see every lift.',
              style: style,
            ),
          ),
        for (final i in matches) ...[
          if (i != matches.first) const SizedBox(height: 6),
          _row(i),
        ],
      ],
    );
  }
}

/// Adding a set to an exercise. Not a change to
/// what a set holds: nothing he entered is lost if it fails, so Finish does
/// not wait for it.
String _rowsChange(SessionExercise exercise) => rowsChange(exercise.id);

/// Removing an exercise he added. Apart from [_rowsChange]: a set added to
/// it afterwards does not mean that it was removed.
String _removalChange(SessionExercise exercise) => 'remove:${exercise.id}';

/// How the name of every change to what a set holds begins: its reps or
/// seconds, its weight, its tick. These are what a finished workout keeps,
/// so Finish waits for them; a rest timer's change is not one.
const String _setChange = SetChange.prefix;
bool _isSetChange(String change) => change.startsWith(_setChange);

/// True if something he entered in [set] is among [unsaved]: it could not
/// be stored and has not been stored since.
bool _unsavedIn(Set<String> unsaved, SessionSet set) =>
    unsaved.contains(_repsChange(set)) || unsaved.contains(_weightChange(set));

/// The same for any set of [exercise].
bool _unsavedInExercise(Set<String> unsaved, SessionExercise exercise) =>
    exercise.sets.any((SessionSet set) => _unsavedIn(unsaved, set));

/// The largest numbers a set accepts: the prototype's limits.
const double _maxReps = 999;
const double _maxWeightLb = 2000;
const double _maxAddedWeightLb = 400;

/// What goes back to the workout page after an entry about the workout was
/// saved: which entry it was, and nothing of its words. The id is held on
/// screen only, to ask whether the entry is still in his journal, and is
/// never stored with the workout. It is told once: a route's extra can come
/// back, as [FinishNowRequest] says.
class WroteAboutWorkout {
  WroteAboutWorkout(this.entryId);

  final String entryId;

  bool _told = false;

  /// True the first time it is asked, and never again.
  bool tell() {
    if (_told) return false;
    return _told = true;
  }
}

/// What "Finish now" on Train's "Workout in progress" card sends with the
/// address of the workout page (record `2026-12-05-workout-never-finished`,
/// choice A): the workout he tapped it for, the moment he tapped it, and a
/// token that is good for one use in this run of the app.
///
/// A route's extra can come back: a page built again from the same
/// address, or, in the web preview, the browser's Back and Forward. The
/// token makes sure a request finishes nothing a second time.
class FinishNowRequest {
  /// A new request, good for one use by the store that issued it.
  FinishNowRequest.issue({
    required LocalStore store,
    required this.day,
    required this.sessionId,
    required this.tappedAt,
  }) : _store = WeakReference(store);

  // A request may survive in navigation history. It must not keep a local
  // store alive, and an equal owner ID is not the same open store.
  final WeakReference<LocalStore> _store;
  bool _claimed = false;

  bool _belongsTo(LocalStore store) => identical(_store.target, store);

  /// The day of the workout: the page's day.
  final LocalDate day;

  /// The id of the workout the card showed when he tapped.
  final String sessionId;

  /// The moment of the tap on Train.
  final DateTime tappedAt;

  bool _claim(LocalStore store) {
    if (_claimed) return false;
    _claimed = true;
    return _belongsTo(store);
  }
}

/// What a 'Workout brief' button was drawn for. A tap opens the brief only
/// while the page still shows exactly this.
typedef _BriefAt = ({
  LocalStore store,
  LocalDate day,
  String? sessionId,
  int planDay,
  CoachBrief brief,
});

/// One day's workout: the plan before it is started, the set rows while it
/// is in progress, and a locked summary once it is finished. The
/// prototype's `drawWorkoutPageNow`.
class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({
    super.key,
    required this.day,
    required this.onBack,
    this.sessionId,
    this.finishNow,
    this.onWriteAbout,
    this.wroteAboutIt,
  });

  /// One workout of [day] by its id, when the day has more than one; null
  /// for the workout the day shows.
  final String? sessionId;

  /// The local day the page is for. A session belongs to the day it was
  /// started on.
  final LocalDate day;

  /// Returns to Train.
  final VoidCallback onBack;

  /// Set when "Finish now" on Train's "Workout in progress" card opened
  /// the page: once the workout is loaded, the page does what a tap on its
  /// own Finish button does, once. See [FinishNowRequest].
  final FinishNowRequest? finishNow;

  /// Opens a new private journal entry about the finished workout. With
  /// none the summary has no such button.
  final void Function(AboutWorkout about)? onWriteAbout;

  /// He has just come back from saving such an entry: the summary says so,
  /// once, while the entry is in his journal. The words stay there.
  final WroteAboutWorkout? wroteAboutIt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(localStoreProvider);
    return _StoreWorkout(
      key: ValueKey((store, day, sessionId)),
      page: this,
      store: store,
    );
  }
}

// Controllers, queued edits and captured Finish buttons all belong to one
// open store. A second store can have the same owner and workout IDs.
class _StoreWorkout extends ConsumerStatefulWidget {
  const _StoreWorkout({
    required super.key,
    required this.page,
    required this.store,
  });

  final WorkoutPage page;
  final LocalStore store;

  @override
  ConsumerState<_StoreWorkout> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends ConsumerState<_StoreWorkout> {
  WorkoutPage get page => widget.page;
  WorkoutView? _viewForStore(AsyncValue<WorkoutView> state) =>
      _completedView(state);

  /// What this page asks for: the workout it was opened by, or what the day
  /// shows, or, once [_byId] is true, the workout it shows.
  WorkoutKey get _key => WorkoutKey(
    widget.page.day,
    widget.page.sessionId ?? (_byId ? _shown : null),
  );

  /// The id of the workout this page shows: the first one it was drawn with.
  /// The page stays on it, whatever else the day comes to hold: a later
  /// workout of the same day, from his other phone, never takes the place of
  /// the one he is logging, finishing or reading. Null until a workout is
  /// drawn, and again if that one is no longer in the store.
  String? _shown;

  /// True once the day shows another workout than [_shown]. From then on the
  /// page asks for [_shown] by its id. Until then it asks for the day's, so
  /// a page whose day never holds a second workout reads nothing twice.
  bool _byId = false;

  /// The last completed view for this store and workout page, kept during
  /// a reload or read error so the boxes keep the keyboard and typed input.
  WorkoutView? _drawn;

  WorkoutView? _completedView(AsyncValue<WorkoutView> state) {
    final view = state.isLoading || state.hasError ? null : state.asData?.value;
    return identical(view?.store, widget.store) ? view : null;
  }

  bool _busy = false;

  /// What the page now offers a brief for, or null.
  _BriefAt? _briefAt;

  // A sheet on the root navigator can outlive the workout that opened it.
  _BriefAt? _reading;
  ModalRoute<void>? _briefRoute;

  void _retireBrief() {
    _reading = null;
    final route = _briefRoute;
    _briefRoute = null;
    if (route != null) _removeBrief(route);
  }

  void _removeBrief(ModalRoute<void> route) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      })
      ..ensureVisualUpdate();
  }

  /// The summary says that an entry about the workout was saved. Said until
  /// he goes to another tab or page: he can delete the entry there.
  late bool _sayWrote = widget.page.wroteAboutIt?.tell() ?? false;

  /// The day it was when the page was opened.
  late final LocalDate _openedOn;

  /// What could not be stored and has not been stored since, by what was
  /// being changed: one set's reps, one exercise's rest timer, the start,
  /// the finish. The page says "That did not save" while any is left.
  final Set<String> _unsaved = <String>{};

  final _saves = WorkoutSaveBarrier();

  /// The same for the changes to what a set holds, and nothing else. Their
  /// answers come straight from the session's queue, so a write that stands
  /// behind them in it can wait for this.
  Future<void> _setsAnswered = Future<void>.value();

  /// The sets the finish check pointed at, outlined until they are fixed.
  Set<String> _needsFixing = const <String>{};

  // Finish is at the bottom, while Finish now on Train opens at the top.
  // The target may be many lazily built exercises away in either direction.
  // Overlap each viewport so variable-height rows cannot be skipped. Only the
  // label gets a key, keeping all number fields and their controllers intact.
  _WorkoutTarget? _target;
  // Once Find set marks a field, keep its cue while that field is unsaved,
  // even when the pending scroll or focus has been cancelled.
  _WorkoutTarget? _failedSetTarget;
  // A lazy viewport can correct its offset during layout as more rows are
  // measured. Only actual scrolls notify the controller. Track those so a
  // user gesture cancels a jump, while a layout correction can settle.
  int _scrollRevision = 0;
  void Function(Duration)? _afterFeed;
  VoidCallback? _afterKeyboard;
  _FailedSet? _visibleFailure;

  void _cancelReveal() {
    _target = null;
    _afterFeed = null;
    _afterKeyboard = null;
  }

  bool get _typing =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  void _revealTarget(
    _WorkoutTarget target,
    String sessionId,
    LocalStore store, {
    int? selectedAt,
    bool reviewing = false,
  }) {
    var remaining = 300;
    var aligned = false;
    bool? forward;
    var reversed = false;
    WorkoutSession? checked;
    var expectedScroll = selectedAt ?? _scrollRevision;
    void advance(Duration _) {
      if (!mounted ||
          !_onScreen ||
          !identical(_target, target) ||
          !identical(ref.read(localStoreProvider), store) ||
          _shown != sessionId ||
          _busy ||
          _reordering ||
          !_scroll.hasClients ||
          remaining-- <= 0)
        return;
      final session = _orderSession;
      if (session == null ||
          session.id != sessionId ||
          session.finished ||
          session.ownerId != store.ownerId)
        return;
      if (target.destination != _Destination.set &&
          !target.hasExerciseIn(session)) {
        return;
      }
      final failure = target.failure;
      if (failure != null) {
        if (_typing ||
            _visibleFailure != failure ||
            !_unsaved.contains(failure.change)) {
          return;
        }
        if (!identical(session, checked)) {
          if (_firstFailedSet(session) != failure) return;
          checked = session;
        }
      }
      if (target.destination == _Destination.set &&
          failure == null &&
          !identical(session, checked)) {
        // An optional review is navigation to this row, even if it was
        // just completed elsewhere. Never fall back to a similar name.
        final ready = reviewing
            ? session.exercises.any(
                (exercise) => exercise.sets.any((set) => set.id == target.id),
              )
            : checkBeforeFinish(
                session,
              ).fixes.any((issue) => issue.setId == target.id);
        if (!ready) {
          // Finish read the stored changes directly. Resume on a fresh
          // snapshot instead of spinning or abandoning an edit in transit.
          _afterFeed = advance;
          return;
        }
        checked = session;
      }
      final position = _scroll.position;
      if (position.isScrollingNotifier.value ||
          expectedScroll != _scrollRevision)
        return;
      final heading = target.label.currentContext;
      final marker = heading?.findRenderObject();
      if (marker != null && marker.attached) {
        unawaited(position.ensureVisible(marker, alignment: 0.4));
        // Revealing a lazy child can build earlier rows of a different
        // height. Align once more after layout unless he has scrolled away.
        if (!aligned) {
          aligned = true;
          expectedScroll = _scrollRevision;
          WidgetsBinding.instance
            ..addPostFrameCallback(advance)
            ..ensureVisualUpdate();
          return;
        }
        if (heading != null) {
          final focus = Focus.of(heading)..requestFocus();
          if (!kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.iOS)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted &&
                  _onScreen &&
                  identical(_target, target) &&
                  identical(ref.read(localStoreProvider), store) &&
                  focus.hasPrimaryFocus &&
                  marker.attached &&
                  (target.destination != _Destination.rest ||
                      _canJump(session, target: target))) {
                marker.sendSemanticsEvent(const FocusSemanticEvent());
              }
            });
          }
        }
        return;
      }
      if (target.destination != _Destination.set &&
          forward == null &&
          position.extentBefore > 0) {
        // A lazy viewport can underestimate its end. For an unbuilt lift,
        // start at the known beginning instead of guessing its direction.
        forward = true;
        position.jumpTo(position.minScrollExtent);
        expectedScroll = _scrollRevision;
        WidgetsBinding.instance
          ..addPostFrameCallback(advance)
          ..ensureVisualUpdate();
        return;
      }
      forward ??= position.extentBefore < position.extentAfter;
      final delta = position.viewportDimension * (forward! ? 0.9 : -0.9);
      final next = (position.pixels + delta)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      if (next == position.pixels) {
        // He could have moved during the read before the question appeared.
        // Try the other side once, keeping the overall frame limit.
        if (reversed) return;
        reversed = true;
        forward = !forward!;
      } else {
        position.jumpTo(next);
      }
      expectedScroll = _scrollRevision;
      WidgetsBinding.instance
        ..addPostFrameCallback(advance)
        ..ensureVisualUpdate();
    }

    WidgetsBinding.instance
      ..addPostFrameCallback(advance)
      ..ensureVisualUpdate();
  }

  ModalRoute<dynamic>? _liftPickerRoute;
  bool _pickingLift = false;

  /// False while the page's tab is offstage. Unlike [_onScreen], a route
  /// over the page, such as the picker itself, does not change it.
  bool _branchActive = true;

  void _retireLiftPicker() {
    final route = _liftPickerRoute;
    if (route == null) return;
    _liftPickerRoute = null;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      })
      ..ensureVisualUpdate();
  }

  bool _canJump(WorkoutSession session, {_WorkoutTarget? target}) {
    if (!_ownsStore ||
        !_branchActive ||
        _busy ||
        _reordering ||
        _shown != session.id ||
        ref.read(discardedSessionsProvider).contains(session.id)) {
      return false;
    }
    // Local navigation can follow the same retained order as the rows
    // during a failed reload. Writes still require their own checks.
    final current = _orderSession;
    return current != null &&
        current.id == session.id &&
        current.ownerId == widget.store.ownerId &&
        current.day == widget.page.day &&
        !current.finished &&
        (target == null || target.hasExerciseIn(current));
  }

  _FailedSet? _firstFailedSet(WorkoutSession session) {
    if (session.finished || !_unsaved.any(_isSetChange)) return null;
    final failures = _writes.failures(session.id);
    for (final exercise in session.exercises) {
      for (final set in exercise.sets) {
        for (final change in SetChange.of(set.id)) {
          final attempt = failures[change];
          if (attempt == null || !_unsaved.contains(change)) continue;
          final field = change == SetChange.weight(set.id)
              ? 'weight'
              : change == SetChange.tick(set.id)
              ? 'Done tick'
              : exercise.measure == SetMeasure.seconds
              ? 'seconds'
              : 'reps';
          return (
            id: set.id,
            attempt: attempt,
            change: change,
            label: exercise.measure == SetMeasure.tick
                ? '${exercise.name} $field'
                : '${exercise.name} ${exercise.labelOf(set)} $field',
          );
        }
      }
    }
    return null;
  }

  void _goToFailedSet(WorkoutSession drawn, _FailedSet failure) {
    if (!_canJump(drawn) || !_onScreen || !_scroll.hasClients) return;
    final session = _orderSession;
    if (session == null ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false ||
        session.ownerId != widget.store.ownerId ||
        _firstFailedSet(session) != failure) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final target = _WorkoutTarget(failure.id, failure: failure);
    final store = widget.store;
    // Take over motion at the tap. If he scrolls while the keyboard
    // closes, keep the place he chose instead.
    final position = _scroll.position;
    position.jumpTo(position.pixels);
    final selectedAt = _scrollRevision;
    void reveal() {
      if (!identical(_target, target) ||
          !_canJump(drawn) ||
          !_scroll.hasClients) {
        return;
      }
      _revealTarget(target, session.id, store, selectedAt: selectedAt);
    }

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    setState(() {
      _afterFeed = null;
      _target = target;
      _failedSetTarget = target;
      _afterKeyboard = keyboardOpen ? reveal : null;
    });
    if (!keyboardOpen) reveal();
  }

  Future<void> _goToLift(WorkoutSession session) async {
    if (_pickingLift || !_onScreen || !_canJump(session)) return;
    _pickingLift = true;
    _cancelReveal();
    // Dismiss a set's keyboard while keeping a keyboard-focused Go to lift
    // button available for the navigator to restore on Cancel or Back.
    if (_typing) FocusManager.instance.primaryFocus?.unfocus();
    final store = widget.store;
    final provider = workoutViewModelProvider(_key);
    // New controls such as Clear search belong before the results, even if
    // their focus nodes were created later.
    final traversal = ReadingOrderTraversalPolicy(
      requestFocusCallback:
          (node, {alignmentPolicy, alignment, duration, curve}) {
            final target = node.context;
            if (target == null) return;
            node.requestFocus();
            // Search results can move either way. On a wrap the next control
            // is at the opposite end of the dialog from the direction of Tab.
            Scrollable.ensureVisible(
              target,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
            );
            Scrollable.ensureVisible(
              target,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
          },
    );
    int? selectedAt;
    final target = await showFsDialog<_WorkoutTarget>(
      context,
      builder: (_) => Consumer(
        builder: (dialog, dialogRef, _) {
          final route = ModalRoute.of(dialog);
          // The pop result arrives before the exit animation finishes. Inset
          // changes can still rebuild the outgoing dialog during that time.
          if (route?.isActive == true) _liftPickerRoute = route;
          final currentStore = dialogRef.watch(localStoreProvider);
          final current = mounted
              ? (_completedView(dialogRef.watch(provider)) ?? _drawn)?.session
              : null;
          // The tab can be left before the picker is first laid out, when
          // the page has no route to retire yet.
          if (!mounted ||
              (!_pickingLift && route?.isActive != false) ||
              !_branchActive ||
              _shown != session.id ||
              !identical(store, currentStore) ||
              dialogRef.watch(discardedSessionsProvider).contains(session.id) ||
              current?.id != session.id ||
              current?.ownerId != store.ownerId ||
              current?.finished != false) {
            if (route?.isActive == true) _retireLiftPicker();
            return const SizedBox.shrink();
          }
          void answer(_WorkoutTarget? choice) {
            if (dialog.mounted &&
                ModalRoute.isCurrentOf(dialog) == true &&
                _canJump(session, target: choice)) {
              if (choice != null && _scroll.hasClients) {
                final position = _scroll.position;
                // Stop motion already in progress at selection. The reveal
                // still yields to scrolling that starts after this tap.
                position.jumpTo(position.pixels);
                selectedAt = _scrollRevision;
              }
              Navigator.of(dialog).pop(choice);
            }
          }

          return ListenableBuilder(
            listenable: _writes.orders,
            builder: (context, _) {
              final lifts = _writes.inOrderAsked(current!).exercises;
              // The dialog scrolls in the room the search keyboard leaves.
              final content = Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(dialog).bottom,
                ),
                child: FsDialog(
                  title: 'Go to lift',
                  actions: const [],
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FsButton.ghost(
                        label: 'Cancel',
                        onPressed: () => answer(null),
                      ),
                    ),
                    _LiftSearch(
                      lifts: lifts,
                      canInteract: () =>
                          _pickingLift &&
                          _canJump(session) &&
                          TickerMode.valuesOf(this.context).enabled,
                      canSelect: (id, unfinishedOnly) {
                        if (!_pickingLift ||
                            !_canJump(session) ||
                            !TickerMode.valuesOf(this.context).enabled) {
                          return false;
                        }
                        final latest = _orderSession;
                        if (latest == null || latest.id != session.id) {
                          return false;
                        }
                        for (final lift in latest.exercises) {
                          if (lift.id == id) {
                            return !unfinishedOnly ||
                                lift.sets.any((set) => !lift.isLogged(set));
                          }
                        }
                        return false;
                      },
                      rowBuilder: (i, stillVisible) => FsChevronRow(
                        key: ValueKey('fs-jump-lift-${lifts[i].id}'),
                        title: lifts[i].name,
                        subtitle:
                            'Lift ${i + 1} of ${lifts.length} · '
                            '${lifts[i].sets.where((set) => !lifts[i].isLogged(set)).length} of '
                            '${lifts[i].sets.length} ${lifts[i].sets.length == 1 ? 'set' : 'sets'} unlogged',
                        mark: FsRowMark.chevron,
                        onTap: () {
                          if (!stillVisible()) return;
                          answer(
                            _WorkoutTarget(
                              lifts[i].id,
                              destination: _Destination.lift,
                            ),
                          );
                        },
                        action: _canFindRest(lifts[i])
                            ? _FindRest(
                                exercise: lifts[i],
                                number: i + 1,
                                onPressed: () {
                                  if (!stillVisible()) return;
                                  answer(
                                    _WorkoutTarget(
                                      lifts[i].id,
                                      destination: _Destination.rest,
                                    ),
                                  );
                                },
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              );
              return FocusTraversalGroup(
                policy: traversal,
                child: Focus(
                  autofocus: true,
                  skipTraversal: true,
                  includeSemantics: false,
                  child: content,
                ),
              );
            },
          );
        },
      ),
    );
    _pickingLift = false;
    _liftPickerRoute = null;
    if (target == null || !mounted || !_canJump(session)) return;
    // The search keyboard may still be closing. Reveal after it, as the
    // jump to an unsaved set does.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    void reveal() {
      // He may have gone on to type in a box while the keyboard was up.
      if (_typing || !identical(_target, target) || !_canJump(session)) return;
      // Counted from the selection: scrolling since then wins.
      _revealTarget(target, session.id, store, selectedAt: selectedAt);
    }

    setState(() {
      _afterFeed = null;
      _target = target;
      _afterKeyboard = keyboardOpen ? reveal : null;
    });
    if (!keyboardOpen) {
      _revealTarget(target, session.id, store, selectedAt: selectedAt);
    }
  }

  /// True while he puts the exercises in another order: the exercises are
  /// one short row each, an exercise or a superset. From "Reorder" until
  /// "Done".
  bool _reordering = false;
  final _orderListKey = GlobalKey<SliverReorderableListState>();
  bool _movePickerOpen = false;

  /// The block he is dragging by its handle: its first exercise, where it
  /// stood when he picked it up, and how many orders he had asked for by
  /// then ([WorkoutWrites.ordersAsked]). Flutter does not tell the page of a drag
  /// that is cancelled, so this may be of one that is over.
  ({String id, int place, int asked})? _pickedUp;

  /// The place each block has in the workout now, by its first exercise's
  /// id. It is not where the block is drawn while a dropped row comes down.
  final ValueNotifier<Map<String, int>> _places =
      ValueNotifier<Map<String, int>>(const <String, int>{});

  /// Whether the row he let go of is down already. Flutter says so before it
  /// says that he let go, where he does so before the row began to rise.
  bool _isDown = false;

  /// While a row he let go of comes down to its place, the order the short
  /// rows stood in when he let go, by the exercises' ids. The move is made
  /// the moment he lets go; Flutter's list counts on its rows staying where
  /// they are for the quarter of a second until this one is down.
  List<String>? _settling;

  /// True from a tap on "Reorder" or "Done" until the short rows open or
  /// close, or it is decided they do not. A second tap in that time does
  /// nothing.
  bool _opening = false;

  /// The exercises he has tapped "Remove exercise" on, as [build] last read
  /// them from [exercisesLeavingProvider].
  Set<String> _leaving = const <String>{};

  /// True from the tap on Finish until Finish fails or is given up, or
  /// the summary takes the place of the set rows. While it is true the
  /// set boxes and ticks take nothing.
  ///
  /// A change made in that time would take its turn behind the finish.
  /// The store drops a change to a finished workout, and says nothing:
  /// the page would show it as entered and it would be gone.
  bool _finishing = false;

  final ScrollController _scroll = ScrollController();

  /// How tall the page's top was when it was last laid out: the "‹ Back"
  /// row and, in a workout, the clock. It is the same height whether it
  /// stands fixed above the list or scrolls with it. Null until it has
  /// been laid out once. See [_topMeasuredFor] and the page's `build`.
  double? _topHeight;

  /// What [_topHeight] was measured for: the page's width, the text size
  /// and bold text. For anything else it says nothing. Whether the clock is
  /// there is left out: the clock comes when he starts the workout, with
  /// no keyboard open, and the top's new height is measured in that frame
  /// and acted on from the next. Were the height forgotten there, the top
  /// would be drawn in the list for that frame, and on a page scrolled a
  /// little "‹ Back" would jump at the default text size.
  (double, TextScaler, bool)? _topMeasuredFor;

  /// Whether the top scrolls with the list in the frame last built, in
  /// place of standing fixed above it.
  bool _topScrolls = false;

  double _keyboardInset = 0;
  double _jumpHeightWithoutKeyboard = 0;

  /// When the phone puts the app in the background it may stop it at any
  /// moment. Every change is already on its way to the store; this waits
  /// for the last of them.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onInactive: _flush,
    onHide: _flush,
    onPause: _flush,
  );

  WorkoutViewModel get _model =>
      ref.read(workoutViewModelProvider(_key).notifier);

  /// The session's queue of changes, which outlives this page. Taken when
  /// the page opens, in [initState]: it is still needed when the page is
  /// left, when the ref can no longer be read.
  late final WorkoutWrites _writes;

  @override
  void initState() {
    super.initState();
    _openedOn = ref.read(todayDateProvider);
    _writes = ref.read(workoutWritesProvider);
    _writes.picks.addListener(_picksChanged);
    _writes.finishing.addListener(_finishingChanged);
    _writes.removing.addListener(_removingChanged);
    _writes.orders.addListener(_retainedOrderChanged);
    _scroll.addListener(() {
      _scrollRevision++;
      // Check this frame first so a correction can queue its own check
      // after the next layout, when the full warning is actually visible.
      _checkTold();
      _keepFailureInViewAtTop();
    });
    _lifecycle;
    _listen();
    _opened = true;
  }

  ProviderSubscription<AsyncValue<WorkoutView>>? _listening;

  /// Follows the workout this page asks for: see [_key].
  void _listen() {
    _listening?.close();
    _listening = ref.listenManual<AsyncValue<WorkoutView>>(
      workoutViewModelProvider(_key),
      (AsyncValue<WorkoutView>? previous, AsyncValue<WorkoutView> next) {
        if (_completedView(next) case final view?) {
          _loaded(view);
          final waiting = _afterFeed;
          _afterFeed = null;
          if (waiting != null) {
            WidgetsBinding.instance.addPostFrameCallback(waiting);
          }
        }
      },
      fireImmediately: true,
    );
  }

  /// [_key] changed while the page was being drawn.
  void _listenAfterThisFrame() =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _listen();
      });

  /// The workout the page showed is gone, and everything the page knew of it
  /// goes with it: another takes its place with nothing of it to say.
  void _releaseSession() {
    _listFailure = null;
    _retireBrief();
    _retireLiftPicker();
    _shown = null;
    _drawn = null;
    _cancelReveal();
    _failedSetTarget = null;
    _failuresTakenFor = null;
    _finished = null;
    _unsaved.clear();
    _told.clear();
    _forgetPickedUp();
    _reordering = false;
    _sayWrote = false;
    _needsFixing = const <String>{};
  }

  /// Whether what the page asks for now says that [_shown] is not in the
  /// store any more.
  bool _shownIsGone(AsyncValue<WorkoutView> state) {
    final view = _completedView(state);
    return widget.page.sessionId == null &&
        view != null &&
        (_byId ? view.notFound : view.session == null);
  }

  /// Set at the end of [initState]: from then on a change to [_unsaved]
  /// is drawn.
  bool _opened = false;

  /// The id of the workout whose earlier failures this page has taken.
  String? _failuresTakenFor;

  /// The workout this page shows, or the one it is about to show, or null.
  String? get _sessionId => _shown ?? _session?.id;

  WorkoutSession? get _session =>
      _viewForStore(ref.read(workoutViewModelProvider(_key)))?.session;

  /// Order actions work from the same session the rows draw. During a
  /// reload, project just the order onto this page's own same-store read.
  WorkoutSession? get _retainedOrder {
    final session = _drawn?.session;
    return session == null ? null : _writes.inOrderAsked(session);
  }

  WorkoutSession? get _orderSession {
    final state = ref.read(workoutViewModelProvider(_key));
    final completed = _completedView(state);
    return completed == null ? _retainedOrder : completed.session;
  }

  void _retainedOrderChanged() {
    if (!_ownsStore ||
        _completedView(ref.read(workoutViewModelProvider(_key))) != null) {
      return;
    }
    final session = _retainedOrder;
    if (session == null || session.finished) return;
    _updatePlaces(session);
    setState(() {});
  }

  void _updatePlaces(WorkoutSession session) {
    final blocks = exerciseBlocks(session);
    _places.value = <String, int>{
      for (var i = 0; i < blocks.length; i++) blocks[i].first.id: i,
    };
  }

  StreamProvider<WorkoutSession?> get _storedWorkout => _key.sessionId == null
      ? sessionForDayProvider(_key.day)
      : sessionByIdProvider(_key.sessionId!);

  /// Each time the page's workout is loaded or changes. The first time it
  /// shows a workout, the page takes the changes to its sets that failed
  /// after he left an earlier opening of this page, which he was never
  /// told about. Then "Finish now", if it opened the page.
  void _loaded(WorkoutView? view) {
    final session = view?.session;
    // The first workout the page hears of is the one it shows. Another
    // workout of the day: the page stays on its own, and takes nothing of
    // the other.
    if (session != null && session.id != (_shown ??= session.id)) return;
    if (session != null) _updatePlaces(session);
    if ((session?.finished ?? false) && _unsaved.remove(_finishChange)) {
      // Finished after all, perhaps from an earlier opening.
      if (_opened && mounted) setState(() {});
    }
    if (session != null && session.id != _failuresTakenFor) {
      _failuresTakenFor = session.id;
      final earlier = _writes.failed(session.id).difference(_unsaved);
      if (earlier.isNotEmpty) {
        _unsaved.addAll(earlier);
        if (_opened && mounted) setState(() {});
      }
      // What is still waiting from that opening may be stored, or fail,
      // while this page is open: it says so then, without a tap of his.
      unawaited(
        _writes.settled(widget.page.day).then((_) => _takeEarlierFailures()),
      );
    }
    if (widget.page.finishNow != null) _finishOnceLoaded(view);
  }

  /// Takes the changes to the workout's sets that failed after an earlier
  /// opening of this page was left, once every change made so far has had
  /// its turn, and lets go of those stored since. Called when the changes
  /// waiting as the page opened have had their turn, and before Finish and
  /// Remove, which must not go past one.
  void _takeEarlierFailures() {
    if (!mounted) return;
    // Also where the names are the same as before: a second failure of a
    // change is one to be told of by itself.
    _checkTold();
    final failed = _writes.failed(_sessionId);
    final earlier = failed.difference(_unsaved);
    // One taken from an earlier opening may have been stored since, by a
    // later attempt of that page's: the queue knows, and it holds nothing
    // up any more.
    final stored = _unsaved
        .where(
          (String c) =>
              _isSetChange(c) ||
              c == orderChange ||
              c.startsWith(rowsChange('')) ||
              c.startsWith(removalChange('')),
        )
        .toSet()
        .difference(failed);
    if (earlier.isEmpty && stored.isEmpty) return;
    setState(() {
      _unsaved
        ..addAll(earlier)
        ..removeAll(stored);
    });
    // A finish asked for on an earlier opening of this page that was not
    // stored: this page is the one that can say so, and it takes him to
    // where it does.
    if (earlier.contains(_finishChange) && !_finishing) _toTop();
  }

  /// "Finish now": the first time the workout is loaded, Finish is tapped
  /// for him if it is still in progress. Whatever Finish then finds, it
  /// says on this page, as it would after his own tap: a set to fix first,
  /// blank sets to finish without, a finish that could not be stored. A
  /// workout already finished, or gone, is shown as it is.
  ///
  /// Only for the workout he tapped it for, and only once: the request is
  /// used up here whatever follows, so the same request, given back by a
  /// rebuilt route or the browser's history, finishes nothing. The finish
  /// time is the moment of the tap on Train.
  void _finishOnceLoaded(WorkoutView? view) {
    if (view == null) return;
    // Each request carries its own one-use claim. A reused route can
    // receive a new request without creating a new page state.
    final request = widget.page.finishNow!;
    final store = widget.store;
    if (!request._claim(store)) return;
    final session = view.session;
    if (session == null ||
        session.finished ||
        session.id != request.sessionId ||
        session.day != request.day ||
        session.ownerId != store.ownerId) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_onScreen ||
          !identical(widget.page.finishNow, request) ||
          !request._belongsTo(ref.read(localStoreProvider))) {
        return;
      }
      final live = _session;
      if (live != null &&
          !live.finished &&
          live.ownerId == store.ownerId &&
          live.day == request.day &&
          live.id == request.sessionId &&
          _shown == request.sessionId) {
        _finish(request.sessionId, at: request.tappedAt);
      }
    });
  }

  /// A lift was picked, or what became of it is known, on this page or on an
  /// earlier opening.
  void _picksChanged() {
    if (!mounted) return;
    setState(() {});
    // Answered on an earlier opening, perhaps because something he typed
    // there did not save: this page is the one that can say so.
    _takeEarlierFailures();
  }

  @override
  void dispose() {
    _retireBrief();
    _retireLiftPicker();
    // What this page said did not save is forgotten as he leaves it. What
    // failed in the moment he left, or while the line that says so was out
    // of his sight, is not.
    _writes
      ..picks.removeListener(_picksChanged)
      ..finishing.removeListener(_finishingChanged)
      ..removing.removeListener(_removingChanged)
      ..orders.removeListener(_retainedOrderChanged)
      ..forgetTold(_told);
    _lifecycle.dispose();
    _scroll.dispose();
    _places.dispose();
    super.dispose();
  }

  void _flush() {
    _cancelReveal();
    unawaited(_model.flush());
  }

  /// Records whether the last attempt at [change] was stored. True if that
  /// changes what the page has to say.
  ///
  /// A change that failed stays in [_unsaved] until a later attempt at the
  /// same thing is stored. Another change being stored does not clear it:
  /// the one that failed is still not in the store.
  bool _mark(String change, {required bool saved}) {
    return saved ? _unsaved.remove(change) : _unsaved.add(change);
  }

  // The notifier is shared by workout key. A replacement store can have
  // the very same set IDs. Check the rendered store before starting a
  // write, including an edit delivered before the old rows are disposed.
  bool get _ownsStore =>
      mounted && identical(widget.store, ref.read(localStoreProvider));

  /// Follows one write of [change]: if it could not be stored, the page
  /// says so. Writes are stored in the order they were made, so the last
  /// answer for a change is the answer for what he entered last.
  ///
  /// Once the write is stored, [settles] has nothing left to try again
  /// either: see where an exercise is drawn.
  void _track(String change, Future<bool> write, {String? settles}) {
    _cancelReveal();
    final of = _shown;
    final answer = write.then((bool saved) {
      if (of != _shown) return;
      // Kept also after he has left the page: a removal that is still
      // waiting its turn asks what could not be stored.
      var changed = _mark(change, saved: saved);
      if (saved && settles != null) {
        changed = _unsaved.remove(settles) || changed;
      }
      // A second failure of the same change changes nothing on the page,
      // but it is drawn again all the same: see [_told].
      if (mounted && (changed || !saved)) setState(() {});
    });
    _saves.track(answer);
    if (_isSetChange(change)) {
      _setsAnswered = _setsAnswered.then((_) => answer);
    }
  }

  /// The failures he has been told of on this page, each with its attempt
  /// as [WorkoutWrites.failures] numbers them: those there were while the
  /// line that says a change did not save stood on the screen.
  ///
  /// The line is at the head of a list that scrolls, so it can be drawn
  /// and still be out of his sight. [_checkTold] looks.
  final Map<String, int> _told = <String, int>{};

  /// On the line that says a change did not save.
  final GlobalKey _failedLine = GlobalKey();

  // When a save fails below the fold, the lazy list first measures the
  // warning and Find set on the way back. Its layout correction can leave
  // the warning clipped even after a jump to the top. Honor that jump once,
  // yielding to any subsequent scroll. Only _checkTold can count it as seen.
  void _keepFailureInViewAtTop() {
    if (_unsaved.isEmpty ||
        _failedLine.currentContext != null ||
        _scroll.position.pixels != _scroll.position.minScrollExtent)
      return;
    final revision = _scrollRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_ownsStore ||
          !_onScreen ||
          revision != _scrollRevision ||
          !_scroll.hasClients ||
          _failedLine.currentContext == null ||
          _failedLineInSight)
        return;
      final position = _scroll.position;
      if (!position.isScrollingNotifier.value &&
          position.pixels > position.minScrollExtent) {
        position.jumpTo(position.minScrollExtent);
      }
    });
  }

  /// Looks, after the next frame, whether the line that says a change did
  /// not save stands whole on the screen, and if so notes every failure
  /// there is as told. Called whenever the page is laid out again and
  /// whenever it scrolls.
  void _checkTold() {
    if (_unsaved.isEmpty || _checkingTold) return;
    _checkingTold = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _checkingTold = false;
        if (!mounted || !_onScreen || !_failedLineInSight) return;
        _told.addAll(_writes.failures(_sessionId));
      })
      ..ensureVisualUpdate();
  }

  /// Whether this page is the one he looks at, and not kept behind another
  /// tab or under another page. As the last build found it, and it is built
  /// again when that changes.
  bool _onScreen = true;

  bool _checkingTold = false;

  bool get _failedLineInSight {
    final line = _failedLine.currentContext?.findRenderObject();
    if (line is! RenderBox || !line.attached || !line.hasSize) return false;
    final view = RenderAbstractViewport.maybeOf(line);
    if (view == null) return false;
    final list = view as RenderBox;
    final seen = (line.localToGlobal(Offset.zero, ancestor: list) & line.size)
        .intersect(Offset.zero & list.size);
    // Half a point for rounding. A line taller than the list, as with the
    // keyboard open at the largest text sizes, is not seen whole, and so
    // not counted: he hears of it again.
    return seen.width > 0 && seen.height >= line.size.height - 0.5;
  }

  /// He tapped Remove on a row, or it stays, on this page or on an earlier
  /// opening of it, which may have been left before it could say why.
  void _removingChanged() {
    if (!mounted) return;
    setState(() {});
    _takeEarlierFailures();
  }

  /// A finish of this workout began or failed, on this page or on an
  /// earlier opening of it.
  void _finishingChanged() {
    if (!mounted) return;
    setState(() {});
    // One that failed is said here, wherever it was asked for.
    _takeEarlierFailures();
  }

  Future<int> _settleWrites() {
    // Retain the day even if this page closes while a write is pending.
    final day = widget.page.day;
    return _saves.settle(() => _writes.settled(day));
  }

  /// Removes a row he added. From the tap until it is gone, or the answer is
  /// that it stays, it takes no typing: see [WorkoutWrites.removing].
  Future<void> _removeSet(SessionExercise exercise, SessionSet set) async {
    if (!_ownsStore ||
        _writes.removing.value.contains(set.id) ||
        _leaving.contains(set.id))
      return;
    // Every box goes back to showing what is stored: the rows after this
    // one move up.
    FocusManager.instance.primaryFocus?.unfocus();
    final of = _shown;
    final removal = _model.removeSet(exercise, set.id);
    _track(
      removalChange(set.id),
      removal.then((SetRemoval outcome) => outcome != SetRemoval.failed),
    );
    final outcome = await removal;
    if (!mounted || _shown != of) return;
    // Something he typed in it before did not save, perhaps on an earlier
    // opening of this page: the row was kept for it, and the page says so.
    _takeEarlierFailures();
    if (outcome != SetRemoval.removed) return;
    // Nothing of a row that is gone can be stored again: what failed in it
    // holds nothing up.
    setState(() => _unsaved.removeAll(SetChange.of(set.id)));
  }

  /// True if something he entered in a set on this page could not be
  /// stored and has not been stored since. Its box still holds what he
  /// typed, and the set rows stay until it is stored: "Reorder" takes them
  /// away, and what he typed with them.
  bool get _setUnsaved => _unsaved.any(_isSetChange);

  /// Opens the short rows he reorders, or closes them and brings the set
  /// rows back.
  ///
  /// Before they open or close, every change still on its way to the store
  /// has its answer: if a set he typed in did not save, the set rows stay,
  /// with what he typed, and the page says it did not save.
  ///
  /// What may have changed while it waited is looked at again after: the
  /// short rows open only on a workout still in progress, that he is not
  /// finishing, with no set left unsaved.
  Future<void> _toggleReorder() async {
    if (_opening) return;
    _opening = true;
    try {
      int revision;
      do {
        revision = await _saves.settle(() async {
          if (mounted) await _model.flush();
        });
        if (!mounted) return;
      } while (_saves.changedSince(revision));
    } finally {
      _opening = false;
    }
    if (!mounted) return;
    if (_reordering) {
      // Every move has its answer. One that was refused has put the rows
      // back by now, and not under his hands after the boxes are open.
      _forgetPickedUp();
      setState(() => _reordering = false);
      return;
    }
    final session = _orderSession;
    if (_setUnsaved ||
        _busy ||
        session == null ||
        session.finished ||
        _boxesClosed(session)) {
      return;
    }
    // A box he was typing in goes, with the rows it was in.
    FocusManager.instance.primaryFocus?.unfocus();
    _forgetPickedUp();
    setState(() => _reordering = true);
  }

  /// Nothing is picked up any more.
  void _forgetPickedUp() {
    _pickedUp = null;
    _isDown = false;
    _settling = null;
  }

  /// He picks up the block at [place], whose first exercise is [id].
  void _pickUp(int place, String id) {
    _forgetPickedUp();
    final session = _sessionId;
    if (session == null) return;
    _pickedUp = (id: id, place: place, asked: _writes.ordersAsked(session));
  }

  /// He lets go of it at [insertAt], a place counted with the row still in
  /// the list. The move is made now, so it is kept whatever he does next.
  void _letGo(int insertAt) {
    final picked = _pickedUp;
    final session = _orderSession;
    final isDown = _isDown;
    _pickedUp = null;
    _isDown = false;
    if (picked == null || session == null) return;
    // Dropped where it was picked up. Nothing moves, unless a move that
    // failed has taken it from there while he held it, and he has moved
    // nothing since: a move he made meanwhile stands.
    if (insertAt == picked.place || insertAt == picked.place + 1) {
      if (picked.asked == _writes.ordersAsked(session.id) &&
          _placeOf(session, picked.id) != picked.place) {
        // Flutter sends no onReorderItem for a same-slot drop. End its
        // animation before retrying the order a failed save rolled back.
        _orderListKey.currentState?.cancelReorder();
        _moveRow(picked.id, picked.place);
      }
      return;
    }
    if (!isDown) {
      setState(() {
        _settling = <String>[for (final e in session.exercises) e.id];
      });
    }
    _moveRow(picked.id, insertAt > picked.place ? insertAt - 1 : insertAt);
  }

  /// The row he let go of is down in its place. Its move is made in [_letGo].
  void _cameDown() {
    if (_settling == null) {
      _isDown = true;
    } else {
      setState(_forgetPickedUp);
    }
  }

  /// The session backing a Move button or its open picker, while the workout
  /// is current and can still be changed.
  WorkoutSession? _sessionForMove(String sessionId) {
    if (!_ownsStore ||
        !_reordering ||
        _opening ||
        _busy ||
        _setUnsaved ||
        _shown != sessionId ||
        !identical(_writes, ref.read(workoutWritesProvider)) ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.of(context)?.isCurrent == false ||
        ModalRoute.of(Navigator.of(context).context)?.isCurrent == false) {
      return null;
    }
    final session = _orderSession;
    if (session == null ||
        session.id != sessionId ||
        session.finished ||
        _boxesClosed(session)) {
      return null;
    }
    // The view model may still have its previous value when the store has
    // already reported a different session or a finish. A transient read
    // failure can retain the last verified session from the same store.
    final stored = ref.read(_storedWorkout).value;
    return stored != null && stored.id == sessionId && !stored.finished
        ? session
        : null;
  }

  Future<void> _pickMove(String sessionId, String id) async {
    if (_movePickerOpen) return;
    final session = _sessionForMove(sessionId);
    if (session == null) return;
    final blocks = exerciseBlocks(session);
    final place = blocks.indexWhere((block) => block.first.id == id);
    if (place < 0 || blocks.length < 2) return;
    final exerciseIds = blocks[place].map((e) => e.id).toList();
    final picker = _MoveBlockDialog(
      workout: _key,
      storedWorkout: _storedWorkout,
      writes: _writes,
      sessionId: sessionId,
      exerciseIds: exerciseIds,
    );

    _movePickerOpen = true;
    try {
      final move = await showFsDialog<_Move>(context, builder: (_) => picker);
      if (move == null) return;
      final current = _sessionForMove(sessionId);
      if (current == null ||
          _moveBlockIndex(exerciseBlocks(current), exerciseIds) < 0) {
        return;
      }
      _moveBy(sessionId, id, move);
    } finally {
      _movePickerOpen = false;
    }
  }

  /// Moves the block whose first exercise is [id] from its current place.
  /// A picker may be open through a failed save, and a screen reader may
  /// act while the drawn order still shows a dropped row coming down.
  void _moveBy(String sessionId, String id, _Move move) {
    final session = _sessionForMove(sessionId);
    if (session == null) return;
    final place = _placeOf(session, id);
    if (place < 0) return;
    final last = exerciseBlocks(session).length - 1;
    _moveRow(id, switch (move) {
      _Move.toStart => 0,
      _Move.up => place == 0 ? 0 : place - 1,
      _Move.down => place == last ? last : place + 1,
      _Move.toEnd => last,
    });
  }

  static int _placeOf(WorkoutSession session, String id) => exerciseBlocks(
    session,
  ).indexWhere((List<SessionExercise> block) => block.first.id == id);

  /// Moves the block whose first exercise is [id] to [to]. The page shows the
  /// new order at once; if it cannot be stored, the page says so and goes
  /// back to the last order that was. A block that stands there already is not
  /// moved: nothing is stored, so nothing is said to be.
  void _moveRow(String id, int to) {
    if (!_ownsStore) return;
    final session = _orderSession;
    if (session == null ||
        session.id != _shown ||
        _placeOf(session, id) == to) {
      return;
    }
    _track(orderChange, _model.moveBlock(session, id, to));
  }

  /// Whether "Alt" is offered on [exercise]: nothing is entered in it, also
  /// not something that did not save, and there is a lift to pick. That is
  /// one the seed lists for it or, for a lift he swapped in, the plan's own.
  /// [library] is null until the program is read; the workout itself never
  /// waits for it.
  bool _offersSwap(
    WorkoutSession session,
    SessionExercise exercise,
    WorkoutLibrary? library,
  ) {
    if (!exercise.canSwap || _anyUnsavedIn(exercise)) {
      return false;
    }
    if (hasAlternates(
      exercise.movementId,
      measure: exercise.measure,
      without: notOffered(library, session, exercise),
    )) {
      return true;
    }
    return library != null && plannedLiftOf(library, session, exercise) != null;
  }

  /// True if anything he entered in [exercise], a tick too, could not be
  /// stored and has not been stored since.
  bool _anyUnsavedIn(SessionExercise exercise) => exercise.sets.any(
    (SessionSet set) =>
        _unsavedIn(_unsaved, set) || _unsaved.contains(_tickChange(set)),
  );

  /// Shows what he can do in place of [exercise], and puts what he picks
  /// there, for this session only.
  Future<void> _swap(WorkoutSession session, SessionExercise exercise) async {
    if (!_ownsStore || _choosing) return;
    _choosing = true;
    final SwapLift? lift;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      final model = _model;
      List<SwapGroup>? groups;
      try {
        groups = await model.swapsFor(session, exercise);
      } catch (_) {
        // The list says it could not be loaded.
      }
      if (!_ownsStore || _boxesClosed(session)) return;
      lift = await _askForStore<SwapLift>(
        widget.store,
        SwapDialog(name: exercise.name, groups: groups),
      );
    } finally {
      // Release only this picker. A later picker may be reading its list
      // by the time the store answers the first swap.
      _choosing = false;
    }
    if (!_ownsStore || lift == null || _boxesClosed(session)) return;
    await _model.swap(exercise, lift);
    if (mounted) _takeEarlierFailures();
  }

  /// The lift he picked in [exercise]'s place, unless it stands there.
  SwapPick? _pickFor(SessionExercise exercise) {
    final pick = _writes.picks.value[exercise.id];
    return pick == null || pick.movementId == exercise.movementId ? null : pick;
  }

  /// True from his pick until the page shows the lift he picked in
  /// [exercise]'s place, or the answer is that it was not put there.
  bool _swapPending(SessionExercise exercise) {
    final pick = _pickFor(exercise);
    return pick != null && pick.state != SwapState.notMade;
  }

  /// The name of the lift he picked in [exercise]'s place and did not get.
  String? _notMade(SessionExercise exercise) {
    final pick = _pickFor(exercise);
    return pick?.state == SwapState.notMade ? pick!.name : null;
  }

  /// True while the list of swaps is being read or is open.
  bool _choosing = false;

  Object? _pendingPicker;

  // A failed lookup is independent of any unsaved workout edits.
  Object? _listFailure;

  bool _canChangeExercises(WorkoutSession session) =>
      mounted &&
      TickerMode.valuesOf(context).enabled &&
      ModalRoute.of(context)?.isCurrent == true &&
      ModalRoute.of(Navigator.of(context).context)?.isCurrent != false &&
      _session?.id == session.id &&
      _session?.finished == false &&
      !_boxesClosed(session);

  /// Opens the list he adds an exercise from.
  Future<void> _openAddExercise(WorkoutSession session) async {
    if (_busy || !_canChangeExercises(session)) return;
    final owner = ref.read(localStoreProvider);
    if (!identical(widget.store, owner) || session.ownerId != owner.ownerId) {
      return;
    }
    final request = _pendingPicker = Object();
    bool current() =>
        identical(_pendingPicker, request) &&
        _canChangeExercises(session) &&
        identical(ref.read(localStoreProvider), owner);

    // The tab stays mounted. Retire the read on the first covered frame,
    // even if he returns before it completes. Don't schedule extra frames.
    void watchPicker(Duration _) {
      if (!mounted || !identical(_pendingPicker, request)) return;
      if (!current()) {
        setState(() {
          _pendingPicker = null;
          _busy = false;
        });
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback(watchPicker);
    }

    WidgetsBinding.instance.addPostFrameCallback(watchPicker);
    var opened = false;
    FocusManager.instance.primaryFocus?.unfocus();
    // Finish waits too: the sheet is over the page, and what he adds there
    // belongs to the workout before it is locked.
    setState(() {
      _listFailure = null;
      _busy = true;
    });
    try {
      final model = _model;
      List<ExerciseChoice>? choices;
      try {
        choices = await model.exercisesToAdd(session);
      } catch (_) {
        if (!session.isOwn) {
          if (current()) setState(() => _listFailure = request);
          return;
        }
      }
      if (!mounted || !current()) return;
      opened = true;
      _pendingPicker = null;
      await showAddExerciseSheet(
        context,
        store: owner,
        choices: choices,
        privateIds: session.isOwn
            ? session.exercises.map((e) => e.movementId).toSet()
            : null,
        onAdd:
            ({
              required ExerciseChoice choice,
              required int sets,
              required int reps,
              required int restSeconds,
            }) => model.addExercise(
              session,
              store: owner,
              choice: choice,
              sets: sets,
              reps: reps,
              restSeconds: restSeconds,
            ),
      );
    } finally {
      // A new picker can already own the busy state after a tab change.
      if (mounted && (opened || identical(_pendingPicker, request))) {
        setState(() {
          _pendingPicker = null;
          _busy = false;
        });
      }
    }
  }

  /// Removes an exercise he added. It is closed from the tap on, on this
  /// page and on one he opens after it: see [ExercisesLeaving].
  Future<void> _removeExercise(
    WorkoutSession session,
    SessionExercise exercise,
  ) async {
    if (!_ownsStore ||
        _busy ||
        _reordering ||
        _shown != session.id ||
        !_canChangeExercises(session) ||
        !identical(_writes, ref.read(workoutWritesProvider)) ||
        ref.read(workoutBeingDiscardedProvider) == session.id ||
        ref.read(discardedSessionsProvider).contains(session.id) ||
        ref.read(exercisesLeavingProvider).contains(exercise.id) ||
        _unsavedInExercise(_unsaved, exercise) ||
        _swapPending(exercise)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    // What he typed in it a moment ago may still be on its way to the
    // store, and may yet fail.
    final typed = _setsAnswered;
    final writes = _writes;
    final sessionId = session.id;
    final removal = _model.removeExercise(
      exercise,
      store: widget.store,
      sessionId: sessionId,
      nothingUnsaved: () async {
        await typed;
        return !_unsavedInExercise(writes.failed(sessionId), exercise);
      },
    );
    _track(
      _removalChange(exercise),
      removal.then(
        (ExerciseRemoval outcome) => outcome != ExerciseRemoval.failed,
      ),
    );
    final outcome = await removal;
    if (!_ownsStore || _shown != sessionId) return;
    if (outcome != ExerciseRemoval.removed) {
      // It was kept if something he typed on an earlier opening of this
      // page could not be stored: the page says so.
      _takeEarlierFailures();
      return;
    }
    // A rest timer or a set that did not save is gone with the exercise:
    // there is nothing left to try again.
    setState(() {
      _unsaved
        ..remove(_restChange(exercise))
        ..remove(_rowsChange(exercise));
    });
  }

  /// [seen] is the week the Start button was drawn from.
  Future<void> _start(WeekSeen seen) async {
    if (!_ownsStore || _busy) return;
    final view = _completedView(ref.read(workoutViewModelProvider(_key)));
    if (view?.canStart != true || view?.seen != seen) return;
    setState(() {
      _busy = true;
      _weekChanged = false;
    });
    final WorkoutLibrary library;
    try {
      library = await ref.read(workoutLibraryProvider.future);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          if (_shown == null) _mark(_startChange, saved: false);
        });
      }
      return;
    }
    if (!_ownsStore) return;
    // Decision Q11: the prayer comes first, and "Not now" starts nothing.
    final amen = await _askForStore<bool>(
      widget.store,
      WorkoutPrayerDialog(lines: library.prayerLines),
    );
    if (!_ownsStore) return;
    if (amen != true || _shown != null) {
      setState(() => _busy = false);
      return;
    }
    final outcome = await _model.start(seen);
    if (!_ownsStore) return;
    setState(() {
      _busy = false;
      if (_shown != null) return;
      _weekChanged = outcome == StartOutcome.weekChanged;
      _mark(_startChange, saved: outcome != StartOutcome.failed);
    });
  }

  /// He asked to start the day's workout, and his week had changed since the
  /// page showed it to him. Said until he taps Start again.
  bool _weekChanged = false;

  /// Midnight passed between opening the page and Amen (FNS-004): the page
  /// was opened on its own day, a day with a workout, that day is over, and
  /// nothing was started. Whether midnight came before he tapped Start,
  /// while the prayer was open, or while the page was still loading, the
  /// page says it is a new day. Read from what is true now, not kept: if
  /// the clock is set back to the day, as after a change of time zone,
  /// Start is offered again and the line goes; a clock set back to an
  /// earlier day does not make it a new day.
  bool _isNewDay(WorkoutView view) =>
      _openedOn == widget.page.day &&
      view.today.compareTo(widget.page.day) > 0 &&
      view.session == null &&
      view.heldOn == null &&
      (view.planDay?.startable ?? false);

  /// [tappedOn] is the id of the workout the Finish button was drawn for:
  /// the one on screen when he tapped, or the one "Finish now" on Train was
  /// tapped for. It is the one checked and finished, whatever the day shows
  /// by then. On a page opened by an id it is that id. It is not read again
  /// at the tap: a later workout of the same day can reach the view model a
  /// moment before the page is drawn again.
  ///
  /// [at] is when he tapped, where that was elsewhere; else it is now.
  Future<void> _finish(String tappedOn, {DateTime? at}) async {
    if (!_ownsStore) return;
    _cancelReveal();
    // When he tapped: the time the workout is finished at, however long
    // the saves and the check before it take.
    final tappedAt = at ?? ref.read(clockProvider).now();
    if (_busy) return;
    // The keyboard closes with the boxes: what the box he was in shows
    // from here on is what is stored.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _finishing = true;
    });
    final tapped = _sessionId;
    final writes = _writes;
    try {
      await _finishNow(tappedOn, tappedAt);
    } catch (_) {
      // Nothing was finished, and nothing said why.
      if (mounted && tappedOn == _shown) {
        setState(() => _mark(_finishChange, saved: false));
        _toTop();
      } else {
        // He has left: the next opening says so.
        writes.failedFor(tapped, _finishChange);
      }
    } finally {
      // Whichever way it ended. After a finish that was stored the boxes
      // stay closed until the page is redrawn with the summary: see
      // [_boxesClosed].
      if (mounted)
        setState(() {
          _finishing = false;
          _busy = false;
        });
    }
  }

  /// The id of the session a finish was stored for. Its rows stay closed
  /// until the store's redraw replaces them with the summary.
  String? _finished;

  /// Whether the set boxes and ticks of [session] take nothing now.
  ///
  /// Nor while it is being discarded from Train: what he typed would take
  /// its turn behind the deletion and be lost without a word.
  bool _boxesClosed(WorkoutSession session) =>
      _finishing ||
      _finished == session.id ||
      _writes.finishing.value.contains(session.id) ||
      _discarding == session.id;

  /// The id of the workout being discarded from Train, as [build] last
  /// read it, or null.
  String? _discarding;

  /// Whether [set] still takes a change, asked at the moment the change
  /// comes and not when the row was drawn: a box is closed by the next
  /// drawing of the page, and a change can come before that. One that
  /// came after its row's removal, a finish or a discard was sent to the
  /// store would take its turn behind it, and the store would drop it
  /// without a word.
  ///
  /// Closed from the tap on Finish ([_finishing]), as the contract has it:
  /// every keystroke before the tap was already sent to the store, and
  /// Finish waits for those. One that came later, while "Finish anyway" is
  /// asked, would be stored after the check and locked in unchecked.
  bool _takes(
    WorkoutSession session,
    SessionExercise exercise,
    SessionSet set,
  ) {
    if (!mounted) return false;
    final leaving = ref.read(exercisesLeavingProvider);
    return !_finishing &&
        _finished != session.id &&
        !_writes.finishing.value.contains(session.id) &&
        ref.read(workoutBeingDiscardedProvider) != session.id &&
        !ref.read(discardedSessionsProvider).contains(session.id) &&
        !_writes.removing.value.contains(set.id) &&
        !leaving.contains(set.id) &&
        !leaving.contains(exercise.id);
  }

  // A root dialog can outlive the store that supplied the exercise names.
  // Hide its contents immediately and remove only this exact dialog route.
  Future<T?> _askForStore<T>(LocalStore store, Widget question) =>
      showFsDialog<T>(
        context,
        builder: (_) => Consumer(
          child: question,
          builder: (context, ref, child) {
            if (identical(ref.watch(localStoreProvider), store)) return child!;
            final stale = ModalRoute.of(context)!;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (stale.isActive) stale.navigator?.removeRoute(stale);
            });
            return const SizedBox.shrink();
          },
        ),
      );

  Future<void> _finishNow(String tappedOn, DateTime tappedAt) async {
    final store = widget.store;
    bool current() =>
        mounted &&
        tappedOn == _shown &&
        identical(ref.read(localStoreProvider), store);

    // A workout is locked as the store holds it, so two things come first.
    // Every set he entered has to be stored: one the store does not hold
    // would be lost for good. And the check below is made on the session
    // read from the store after his last change. The copy this page draws
    // from is redrawn a moment after a write, so it can be a change behind.
    WorkoutSession? session;
    int revision;
    do {
      revision = await _settleWrites();
      if (!mounted) {
        // He left before it was finished: the next opening says so.
        _writes.failedFor(tappedOn, _finishChange);
        return;
      }
      if (!current()) return;
      if (_saves.changedSince(revision)) continue;
      _takeEarlierFailures();
      if (_unsaved.any(_isSetChange)) {
        _toWhatDidNotSave();
        return;
      }
      try {
        session = await _model.storedSession(tappedOn);
      } catch (_) {
        // What would be locked could not be read, so nothing is finished.
        _writes.failedFor(tappedOn, _finishChange);
        if (!current()) return;
        setState(() {
          _busy = false;
          _mark(_finishChange, saved: false);
        });
        _toTop();
        return;
      }
      if (!mounted) {
        _writes.failedFor(tappedOn, _finishChange);
        return;
      }
      // He typed while the store was being read: wait for that too.
      if (!current()) return;
    } while (_saves.changedSince(revision));
    if (session == null ||
        session.finished ||
        session.ownerId != store.ownerId ||
        session.id != tappedOn) {
      setState(() => _busy = false);
      return;
    }
    // The workout would be locked with a lift he picked another one for: that
    // is his to say, wherever on the page he is and whatever is in its rows.
    final notMade = _writes.notMade(session);
    if (notMade.isNotEmpty) {
      final keep = await _askForStore<bool>(
        store,
        _NotSwappedDialog(
          lifts: <({String has, String picked})>[
            for (final (:exercise, :pick) in notMade)
              (has: exercise.name, picked: pick.name),
          ],
        ),
      );
      if (!current()) return;
      if (keep != true) {
        setState(() => _busy = false);
        return;
      }
      for (final (:exercise, pick: _) in notMade) {
        _writes.keepLift(exercise.id);
      }
    }
    final check = checkBeforeFinish(session);
    final emptyWorkout = session.isOwn && session.exercises.isEmpty;
    if (!check.clear || emptyWorkout) {
      final reply = await _askForStore<_FinishReply>(
        store,
        _FinishCheckDialog(check: check, emptyWorkout: emptyWorkout),
      );
      if (!current()) return;
      final hard = check.fixes.isNotEmpty;
      if (hard || reply is! _FinishAnyway) {
        final issue = reply is _ReviewSet ? reply.issue : null;
        setState(() {
          _busy = false;
          _needsFixing = {for (final fix in check.fixes) fix.setId};
          _target = issue == null ? null : _WorkoutTarget(issue.setId);
        });
        if (_target case final target?) {
          _revealTarget(target, tappedOn, store, reviewing: !hard);
        }
        return;
      }
    }
    final finishing = session.id;
    final saved = await _model.finish(finishing, tappedAt);
    if (!current()) return;
    setState(() {
      _busy = false;
      _mark(_finishChange, saved: saved);
      _needsFixing = const <String>{};
      if (saved) _finished = finishing;
    });
    _toTop();
  }

  /// Nothing is finished: he is taken to the notice, and the box he was
  /// typing in goes back to what is stored, as it does when he leaves it.
  void _toWhatDidNotSave() {
    setState(() => _busy = false);
    FocusManager.instance.primaryFocus?.unfocus();
    _toTop();
  }

  /// Finish is at the foot of the page. The summary that replaces the set
  /// rows, and the line that says something did not save, are at the top.
  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Records how tall the top is, each time it is laid out, wherever it
  /// stands. If the page should then be arranged the other way, it is
  /// from the next frame on.
  ///
  /// `build` arranges the page from the height it knows. Where it knows
  /// none for this width and text size, as in the page's first frame or
  /// after the text size changed, it puts the top in the list: drawn there
  /// at the list's start it is where it would stand fixed, and it can
  /// never be squeezed or overflow. The next frame stands it fixed again
  /// wherever the list then has room for a box. The top's height is the
  /// same both ways, so the page cannot go back and forth.
  void _noteTopHeight(
    (double, TextScaler, bool) measuredFor,
    double height,
    double pageHeight,
    double boxHeight,
  ) {
    if (measuredFor == _topMeasuredFor && height == _topHeight) return;
    _topHeight = height;
    _topMeasuredFor = measuredFor;
    if ((pageHeight - height < boxHeight) != _topScrolls) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  /// The text field keeps its caret above the keyboard. After the workout
  /// viewport changes, also bring the whole number box into view.
  void _showTheBoxHeTypesIn(double keyboardInset, double boxHeight) {
    final focus = FocusManager.instance.primaryFocus;
    var remaining = 300;
    int? expectedScroll;
    void reveal(Duration _) {
      if (!mounted ||
          !_onScreen ||
          !_scroll.hasClients ||
          _keyboardInset != keyboardInset ||
          remaining-- <= 0) {
        return;
      }
      final focused = focus?.context;
      if (focused == null ||
          focus?.hasPrimaryFocus != true ||
          focused.findAncestorStateOfType<_WorkoutPageState>() != this) {
        return;
      }
      RenderObject? field;
      focused.visitAncestorElements((ancestor) {
        if (ancestor.widget is! FsNumberField) return true;
        field = ancestor.findRenderObject();
        return false;
      });
      final box = field;
      if (box is! RenderBox ||
          !box.attached ||
          !box.hasSize ||
          box.size.isEmpty) {
        return;
      }
      final RenderObject? viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport is! RenderBox ||
          !viewport.hasSize ||
          viewport.size.isEmpty) {
        return;
      }
      // If the box cannot fit, leave its caret to EditableText. Trying to
      // show one edge would hide the other and keep the page scrolling.
      final available = viewport.size.height;
      if (available < boxHeight) return;
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (top.isFinite && available < box.size.height) return;
      final position = _scroll.position;
      final previous = position.pixels;
      // Flutter can scroll the caret before this callback runs. Keep that
      // adjustment on the first frame, and yield to scrolling thereafter.
      if (expectedScroll != null && expectedScroll != _scrollRevision) return;
      if (!top.isFinite) {
        // After a text resize the sliver can keep the focused row alive
        // outside its layout window. Its index still tells us which way
        // to scroll until the box has a usable position again.
        RenderObject row = box;
        while (row.parent != null &&
            row.parent is! RenderSliverMultiBoxAdaptor) {
          row = row.parent!;
        }
        final sliver = row.parent;
        if (sliver is! RenderSliverMultiBoxAdaptor || row is! RenderBox) return;
        final first = sliver.firstChild;
        final forward =
            first == null || sliver.indexOf(row) >= sliver.indexOf(first);
        final delta = position.viewportDimension * (forward ? 0.9 : -0.9);
        final next = (previous + delta)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
        if (next != previous) position.jumpTo(next);
      } else if (top < 0) {
        unawaited(
          position.ensureVisible(
            box,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          ),
        );
      } else if (top + box.size.height > available) {
        unawaited(
          position.ensureVisible(
            box,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ),
        );
      }
      if (position.pixels == previous) return;
      expectedScroll = _scrollRevision;
      WidgetsBinding.instance
        ..addPostFrameCallback(reveal)
        ..ensureVisualUpdate();
    }

    WidgetsBinding.instance.addPostFrameCallback(reveal);
  }

  /// True if no route covers this page, in its own navigator or in one
  /// around it, such as the root navigator's dialogs and sheets.
  bool get _uncovered {
    var at = context;
    while (true) {
      final route = ModalRoute.of(at);
      if (route == null) return true;
      final navigator = route.navigator;
      if (!route.isCurrent || navigator == null) return false;
      at = navigator.context;
    }
  }

  Future<void> _openBrief(_BriefAt asked) async {
    if (!mounted || _reading != null || _busy || _briefAt != asked) return;
    if (!identical(ref.read(localStoreProvider), asked.store)) return;
    if (!TickerMode.valuesOf(context).enabled || !_uncovered) return;
    final origin = ModalRoute.of(context);
    final root = Navigator.of(context, rootNavigator: true);
    _reading = asked;
    try {
      await showWorkoutBrief(
        context,
        asked.brief,
        attach: (route, sheetRef) {
          // The page may be deactivated but still mounted. Only the
          // sheet's own ref is safe here, even on the first frame.
          final store = sheetRef.watch(localStoreProvider);
          if (!mounted ||
              !identical(store, asked.store) ||
              origin?.isActive == false ||
              (origin?.navigator != root && origin?.isCurrent == false)) {
            _removeBrief(route);
            return false;
          }
          // A normal pop completes before the closing animation. Keep
          // its contents until the sheet is off screen.
          if (!route.isActive) return true;
          if (_reading != asked) {
            _removeBrief(route);
            return false;
          }
          _briefRoute = route;
          return true;
        },
      );
    } finally {
      if (_reading == asked) {
        _reading = null;
        _briefRoute = null;
      }
    }
  }

  @override
  void didUpdateWidget(_StoreWorkout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page.finishNow != null &&
        !identical(widget.page.finishNow, oldWidget.page.finishNow)) {
      _finishOnceLoaded(
        _completedView(ref.read(workoutViewModelProvider(_key))),
      );
    }
    if (!identical(widget.page.wroteAboutIt, oldWidget.page.wroteAboutIt)) {
      _sayWrote = widget.page.wroteAboutIt?.tell() ?? false;
    }
  }

  @override
  Widget build(BuildContext context) {
    _briefAt = null;
    final store = ref.watch(localStoreProvider);
    var state = ref.watch(workoutViewModelProvider(_key));
    if (_shown != null && _shownIsGone(state)) {
      // Discarded, on Train: the page shows what the day shows.
      _releaseSession();
      if (_byId) {
        _byId = false;
        state = ref.watch(workoutViewModelProvider(_key));
        _listenAfterThisFrame();
      }
    }
    // A reload can retain a previous store's last value while it reads.
    // Only this page's own last completed read is safe to draw meanwhile.
    final found = _completedView(state)?.session;
    if (_shown == null) {
      _shown = found?.id;
      if (_shown != null) {
        _unsaved.remove(_startChange);
        _weekChanged = false;
      }
    } else if (found != null && found.id != _shown) {
      _byId = true;
      state = ref.watch(workoutViewModelProvider(_key));
      _listenAfterThisFrame();
    }
    final completed = _completedView(state);
    if (completed != null) _drawn = completed;
    final gone = ref.watch(discardedSessionsProvider);
    final current = completed ?? _drawn;
    final view = gone.contains(current?.session?.id) ? null : current;
    _branchActive = TickerMode.valuesOf(context).enabled;
    if (!_branchActive) {
      _sayWrote = false;
      // The picker is on the root navigator, so it would stay over the
      // other tab.
      _retireLiftPicker();
    }
    _onScreen = _branchActive && (ModalRoute.isCurrentOf(context) ?? true);
    if (!_onScreen || (view == null && _target?.failure != null)) {
      _cancelReveal();
    }
    _checkTold();
    final alertsOff = ref.watch(restAlertsOffProvider).value ?? false;
    final alertsLate = ref.watch(restAlertsLateProvider).value ?? false;
    _leaving = ref.watch(exercisesLeavingProvider);
    _discarding = ref.watch(workoutBeingDiscardedProvider);
    final colors = FsColors.of(context);
    // Asked for only while a lift can still be swapped, and never waited for:
    // see [_offersSwap].
    final library =
        (view?.live ?? false) &&
            view!.session!.exercises.any((SessionExercise e) => e.canSwap)
        ? ref.watch(workoutLibraryProvider).value
        : null;

    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(FsSpacing.page, 20, FsSpacing.page, 2),
      child: FsPageBar(
        onBack: widget.page.onBack,
        trailing: heroDateLine(widget.page.day),
      ),
    );

    FsButton retry() => FsButton.ghost(
      label: 'Try again',
      onPressed: state.isLoading
          ? null
          : () {
              if (_ownsStore) unawaited(_model.retry());
            },
    );

    // Loading, a failed load and a workout not on this phone scroll, as the
    // rest of the page does, so the largest text never cuts them off.
    if (view == null || view.notFound) _retireBrief();
    if (view == null || (view.notFound && state.hasError)) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            bar,
            Padding(
              padding: const EdgeInsets.all(FsSpacing.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    state.hasError
                        ? _workoutLoadFailed
                        : 'Loading the workout…',
                    style: FsText.body.copyWith(color: colors.text),
                  ),
                  if (state.hasError) ...<Widget>[
                    const SizedBox(height: 14),
                    retry(),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (view.notFound) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            bar,
            Padding(
              padding: const EdgeInsets.all(FsSpacing.page),
              child: Text(
                'This workout is not on this phone.',
                key: const ValueKey<String>('fs-workout-not-found'),
                style: FsText.body.copyWith(color: colors.text),
              ),
            ),
          ],
        ),
      );
    }

    final session = completed == null ? _retainedOrder : view.session;
    final supersetLabels = session?.supersetLabels ?? view.supersetLabels;
    final planDay = view.planDay;
    final workout = planDay?.workout;
    // From the workout on screen, never from the date. A started one is read
    // from its own copy.
    final CoachBrief? brief;
    if (session != null) {
      brief = session.finished
          ? null
          : coachBriefFor(
              program: session.program,
              day: session.planDay,
              week: session.planWeek,
              sessionType: session.sessionType,
            );
    } else if (planDay != null && planDay.startable && workout != null) {
      brief = coachBriefFor(
        program: view.seen?.plan?.program ?? '',
        day: workout.day,
        week: workout.week,
        sessionType: workout.sessionType,
      );
    } else {
      brief = null;
    }
    final _BriefAt? briefAt = brief == null
        ? null
        : (
            store: store,
            day: view.day,
            sessionId: session?.id,
            planDay: session?.planDay ?? workout!.day,
            brief: brief,
          );
    _briefAt = briefAt;
    if (_reading != briefAt ||
        !_branchActive ||
        (!_onScreen &&
            Navigator.of(context) !=
                Navigator.of(context, rootNavigator: true))) {
      _retireBrief();
    }
    final String? meta;
    final String title;
    if (session != null) {
      meta = session.isOwn
          ? 'My own workout'
          : _meta(session.planWeek, session.planDay, session.minutes);
      title = session.title;
    } else if (planDay != null && planDay.startable && workout != null) {
      meta = _meta(workout.week, workout.day, workout.minutes);
      title = workout.title;
    } else {
      meta = null;
      title = 'No workout on this day.';
    }

    // The blocks he can move: each exercise, and the superset as one.
    final settling = _settling;
    final blocks = session == null || session.finished
        ? const <List<SessionExercise>>[]
        : exerciseBlocks(
            settling != null && isExerciseOrder(session, settling)
                ? sessionInOrder(session, settling)
                : session,
          );
    final reordering = _reordering && view.live && blocks.length > 1;
    final failedSet = view.live && session != null && !reordering
        ? _firstFailedSet(session)
        : null;
    _visibleFailure = failedSet;
    if (_target?.failure case final targetFailure?) {
      if (targetFailure != failedSet) _cancelReveal();
    }
    if (_failedSetTarget?.failure case final marked?) {
      if (!_unsaved.contains(marked.change) || session?.finished == true) {
        _failedSetTarget = null;
      }
    }
    if (_afterKeyboard != null &&
        MediaQuery.viewInsetsOf(context).bottom == 0) {
      final reveal = _afterKeyboard!;
      _afterKeyboard = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => reveal());
    }

    // Every row of the list has a key of its own. A line that comes or
    // goes above the set rows ("That did not save", "It is a new day")
    // then moves the rows under it, and they keep their boxes: the box he
    // is typing in keeps the keyboard and what he typed. Without keys the
    // list matches rows by place, and each row under the line would be
    // built again from what is stored.
    final rows = <Widget>[
      if (meta != null) ...<Widget>[
        FsLabelCaps(
          meta,
          key: const ValueKey<String>('fs-workout-row-meta'),
          style: FsWorkoutText.meta,
          color: colors.textMuted,
        ),
        const SizedBox(
          key: ValueKey<String>('fs-workout-row-meta-gap'),
          height: 2,
        ),
      ],
      Semantics(
        key: const ValueKey<String>('fs-workout-row-title'),
        header: true,
        child: Text(
          meta == null ? title : title.toUpperCase(),
          semanticsLabel: title,
          style: meta == null
              ? FsText.body.copyWith(color: colors.text)
              : FsWorkoutText.pageTitle.copyWith(color: colors.text),
        ),
      ),
      if (!view.durable)
        _Notice(
          notSavedNotice,
          key: const ValueKey<String>('fs-workout-row-not-durable'),
          color: colors.danger,
        ),
      if (state.hasError)
        Column(
          key: const ValueKey<String>('fs-workout-read-failure'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Notice(_workoutLoadFailed, color: colors.danger, live: true),
            retry(),
          ],
        ),
      if (_isNewDay(view))
        _Notice(
          workoutNewDayNotice,
          key: const ValueKey<String>('fs-workout-new-day'),
          color: colors.highlight,
          live: true,
        ),
      if (_weekChanged && session == null)
        _Notice(
          weekChangedNotice,
          key: const ValueKey<String>('fs-workout-week-changed'),
          color: colors.danger,
          live: true,
        ),
      // Keep the list slot when the last failed edit saves while a field
      // is focused. Removing the slot can move the caret's lazy row.
      Column(
        key: const ValueKey<String>('fs-workout-save-recovery'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_unsaved.isNotEmpty)
            _Notice(
              workoutSaveFailedNotice,
              key: const ValueKey<String>('fs-workout-save-failed'),
              lineKey: _failedLine,
              color: colors.danger,
              live: true,
            ),
          if (failedSet != null)
            FsButton.ghost(
              key: const ValueKey<String>('fs-workout-find-failed-set'),
              label: 'Find set',
              semanticLabel: 'Find ${failedSet.label}',
              onPressed: _busy
                  ? null
                  : () => _goToFailedSet(session!, failedSet),
            ),
        ],
      ),
      if (view.canStart && view.restDay) ...<Widget>[
        // The optional fourth day while it is off: the start is offered
        // quietly, with the app's small button, under one muted line.
        _Notice(
          workoutRestDayNotice,
          key: const ValueKey<String>('fs-workout-rest-day'),
          color: colors.textMuted,
        ),
        const SizedBox(
          key: ValueKey<String>('fs-workout-row-start-gap'),
          height: 8,
        ),
        Align(
          key: const ValueKey<String>('fs-workout-row-start'),
          alignment: AlignmentDirectional.centerStart,
          child: FsButton.mini(
            key: const ValueKey<String>('fs-start-workout'),
            label: 'Pray, then train',
            onPressed: _busy || completed == null
                ? null
                : () => _start(view.seen!),
          ),
        ),
      ] else if (view.canStart) ...<Widget>[
        const SizedBox(
          key: ValueKey<String>('fs-workout-row-start-gap'),
          height: 14,
        ),
        ConstrainedBox(
          key: const ValueKey<String>('fs-workout-row-start'),
          constraints: const BoxConstraints(minHeight: 60),
          child: FsButton(
            key: const ValueKey<String>('fs-start-workout'),
            // v254's words for it (decision Q1). The prototype on
            // `main` says "Start workout".
            label: 'Pray, then train',
            onPressed: _busy || completed == null
                ? null
                : () => _start(view.seen!),
          ),
        ),
      ] else if (session == null &&
          (planDay?.startable ?? false) &&
          // The new-day line says this already, and what to do.
          !_isNewDay(view))
        _Notice(
          view.heldOn != null
              ? '${heldOnLine(view.heldOn!)}. It is done once in a week.'
              : view.day.compareTo(view.today) < 0
              ? 'No workout was logged on this day.'
              : 'You can start this workout on its day.',
          key: const ValueKey<String>('fs-workout-row-not-started'),
          color: colors.textMuted,
        ),
      if (view.live)
        _Notice(
          'Started ${clockTime(session!.startedAtWallClock)}. '
          'Log each set, then rest.',
          key: const ValueKey<String>('fs-workout-row-started'),
          color: colors.textMuted,
        ),
      if (view.live && alertsOff)
        _Notice(
          restAlertsOffNotice,
          key: const ValueKey<String>('fs-rest-alerts-off'),
          color: colors.textMuted,
        ),
      if (view.live && alertsLate) ...<Widget>[
        _Notice(
          restAlertsLateNotice,
          key: const ValueKey<String>('fs-rest-alerts-late'),
          color: colors.textMuted,
        ),
        const SizedBox(
          key: ValueKey<String>('fs-workout-row-on-time-gap'),
          height: 8,
        ),
        Align(
          key: const ValueKey<String>('fs-workout-row-on-time'),
          alignment: AlignmentDirectional.centerStart,
          child: FsButton.mini(
            key: const ValueKey<String>('fs-rest-alerts-on-time'),
            label: restAlertsOnTimeSetting,
            semanticLabel: 'Open the phone\u2019s Alarms and reminders setting',
            onPressed: () => unawaited(
              ref.read(restAlertKeeperProvider).openOnTimeSetting(),
            ),
          ),
        ),
      ],
      const SizedBox(
        key: ValueKey<String>('fs-workout-row-exercises-gap'),
        height: 12,
      ),
      if (briefAt != null &&
          (session == null || blocks.length < 2)) ...<Widget>[
        Align(
          key: const ValueKey<String>('fs-workout-row-brief'),
          alignment: AlignmentDirectional.centerStart,
          child: WorkoutBriefButton(
            onPressed: _busy ? null : () => _openBrief(briefAt),
          ),
        ),
        const SizedBox(
          key: ValueKey<String>('fs-workout-row-brief-gap'),
          height: 12,
        ),
      ],
      if (session == null)
        ..._withSupersets(
          <Widget>[
            for (var i = 0; i < view.planned.length; i++)
              _ExerciseFrame(
                key: ValueKey<String>('fs-workout-row-planned-$i'),
                name: view.planned[i].name,
                prescription: view.planned[i].prescription,
                supersetLabel: view.planned[i].supersetLabel,
              ),
          ],
          <String?>[for (final line in view.planned) line.supersetLabel],
        )
      else if (session.finished)
        _LockedSummary(
          key: const ValueKey<String>('fs-workout-row-summary'),
          session: session,
          onWriteAbout: switch (widget.page.onWriteAbout) {
            final open? => () {
              if (!_ownsStore || _shown != session.id) return;
              open(
                AboutWorkout.fromStore(
                  store: widget.store,
                  day: session.day,
                  title: session.isOwn ? 'My own workout' : session.title,
                ),
              );
            },
            null => null,
          },
          wroteAboutEntry: _sayWrote ? widget.page.wroteAboutIt?.entryId : null,
        )
      else ...<Widget>[
        if (blocks.length > 1) ...<Widget>[
          Wrap(
            key: const ValueKey<String>('fs-workout-row-reorder'),
            alignment: briefAt == null
                ? WrapAlignment.end
                : WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (briefAt != null)
                WorkoutBriefButton(
                  onPressed: _busy ? null : () => _openBrief(briefAt),
                ),
              FsButton.mini(
                key: ValueKey<String>(
                  reordering ? 'fs-reorder-done' : 'fs-reorder-exercises',
                ),
                label: reordering ? 'Done' : 'Reorder',
                semanticLabel: reordering
                    ? 'Done, back to the sets'
                    : 'Reorder the exercises',
                onPressed: _boxesClosed(session) || (!reordering && _setUnsaved)
                    ? null
                    : _toggleReorder,
              ),
            ],
          ),
          const SizedBox(
            key: ValueKey<String>('fs-workout-row-reorder-gap'),
            height: 8,
          ),
        ],
        if (reordering)
          Padding(
            key: const ValueKey<String>('fs-reorder-help'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Drag a handle or tap Move. A superset moves as one. '
              'This order is for today; next week the plan’s order comes '
              'back.',
              semanticsLabel:
                  'Each exercise has the actions Move up and Move down. A '
                  'superset moves as one. This order is for today; next '
                  'week the plan’s order comes back.',
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
          )
        else
          ..._withSupersets(<Widget>[
            for (var i = 0; i < session.exercises.length; i++)
              _LiveExercise(
                key: ValueKey<String>(
                  'fs-workout-row-exercise-${session.exercises[i].id}',
                ),
                page: this,
                index: i,
                exercise: session.exercises[i],
                supersetLabel: i < supersetLabels.length
                    ? supersetLabels[i]
                    : null,
                lastTime: view.lastTimes[session.exercises[i].movementId],
                needsFixing: _needsFixing,
                target: _target,
                failedSetTarget: _failedSetTarget,
                removing: <String>{..._writes.removing.value, ..._leaving},
                sessionId: session.id,
                unsaved: _unsaved,
                onRemove: _removeSet,
                onRemoveExercise: () =>
                    _removeExercise(session, session.exercises[i]),
                takes: (SessionSet set) =>
                    _takes(session, session.exercises[i], set),
                leaving: _leaving.contains(session.exercises[i].id),
                onSwap: _offersSwap(session, session.exercises[i], library)
                    ? () => _swap(session, session.exercises[i])
                    : null,
                notMade: _notMade(session.exercises[i]),
                onKeep: () {
                  if (_ownsStore) _writes.keepLift(session.exercises[i].id);
                },
                closed:
                    _boxesClosed(session) || _swapPending(session.exercises[i]),
                model: _model,
                track: (change, start) {
                  if (!_ownsStore) return;
                  _track(
                    change,
                    start(),
                    settles: _isSetChange(change)
                        ? _removalChange(session.exercises[i])
                        : null,
                  );
                },
              ),
          ], supersetLabels),
        if (!reordering) ...<Widget>[
          const SizedBox(
            key: ValueKey<String>('fs-workout-row-add-exercise-gap'),
            height: 4,
          ),
          if (_listFailure case final failure?)
            Semantics(
              key: const ValueKey<String>('fs-workout-row-exercise-list-error'),
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'The exercise list could not be loaded. Try again.',
                    style: FsText.bodySmall.copyWith(
                      color: FsColors.of(context).danger,
                    ),
                  ),
                  FsButton.mini(
                    key: const ValueKey<String>(
                      'fs-dismiss-exercise-list-error',
                    ),
                    label: 'Dismiss',
                    onPressed: () {
                      if (_ownsStore &&
                          identical(_listFailure, failure) &&
                          _canChangeExercises(session)) {
                        setState(() => _listFailure = null);
                      }
                    },
                  ),
                ],
              ),
            ),
          _Closed(
            key: const ValueKey<String>('fs-workout-row-add-exercise'),
            closed: _boxesClosed(session),
            child: FsButton.ghost(
              key: const ValueKey<String>('fs-add-exercise'),
              label: '+ Add exercise',
              semanticLabel: 'Add exercise',
              onPressed: _busy || _boxesClosed(session)
                  ? null
                  : () => _openAddExercise(session),
            ),
          ),
          const SizedBox(
            key: ValueKey<String>('fs-workout-row-finish-gap'),
            height: 18,
          ),
          ConstrainedBox(
            key: const ValueKey<String>('fs-workout-row-finish'),
            constraints: const BoxConstraints(minHeight: 56),
            child: FsButton(
              key: const ValueKey<String>('fs-finish-workout'),
              label: 'Finish workout',
              onPressed: _busy || _boxesClosed(session)
                  ? null
                  : () => _finish(session.id),
            ),
          ),
        ],
      ],
    ];

    // The "‹ Back" row and the clock stand fixed above the list wherever
    // the list then has room for one number box. Where it would not, as
    // on the smallest iPhone at the largest text size with the keyboard
    // open, they become the first part of what scrolls, so the box he is
    // typing in can be in view (decision Workout-Q21).
    //
    // The rows keep their place on the screen when the top moves: it
    // takes as much room at the head of the scroll view as it gave up
    // above it. The scroll view and its list of rows stay the same widgets
    // in the same place, so every row keeps its boxes, and the box he is
    // in its keyboard.
    // Only the keyboard covers the shortcut. A number box can keep focus
    // after dismissal. Reserve its slot so the rows stay put as he types.
    final hasJump =
        view.live &&
        session != null &&
        session.exercises.length > 1 &&
        !reordering;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final action = hasJump && keyboardInset == 0
        ? FsButton.mini(
            key: const ValueKey<String>('fs-go-to-lift'),
            label: 'Go to lift',
            onPressed: _busy ? null : () => _goToLift(session),
          )
        : null;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints page) {
        _checkTold();
        // Keep the first exercise and its rest controls in reach. At larger
        // text sizes give the clock the full line and measure a separate slot.
        final scaler = MediaQuery.textScalerOf(context);
        final inline =
            hasJump &&
            page.maxWidth - 2 * FsSpacing.page >= 20 * scaler.scale(16);
        final top = <Widget>[
          bar,
          if (session != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                8,
                FsSpacing.page,
                4,
              ),
              child: Row(
                children: [
                  Expanded(child: _ClockBar(session: session)),
                  if (inline && action != null) ...[
                    const SizedBox(width: FsSpacing.block),
                    action,
                  ],
                ],
              ),
            ),
        ];
        final naturalJumpHeight = hasJump && !inline
            ? (scaler.scale(FsText.buttonMini.fontSize!) *
                          FsText.buttonMini.height! +
                      16)
                  .clamp(FsSizes.miniButtonHeight + 4, double.infinity)
                  .ceilToDouble()
            : 0.0;
        if (keyboardInset == 0) _jumpHeightWithoutKeyboard = naturalJumpHeight;
        // The hidden shortcut keeps its previous space while he types.
        // Changing text size under the keyboard cannot add a new slot.
        final jumpHeight = naturalJumpHeight > _jumpHeightWithoutKeyboard
            ? _jumpHeightWithoutKeyboard
            : naturalJumpHeight;
        final jump = jumpHeight > 0
            ? SizedBox(
                height: jumpHeight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    FsSpacing.page,
                    0,
                    FsSpacing.page,
                    4,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: action,
                  ),
                ),
              )
            : null;
        final boxHeight = FsNumberField.heightOf(context);
        final measuredFor = (
          page.maxWidth,
          MediaQuery.textScalerOf(context),
          MediaQuery.boldTextOf(context),
        );
        final known = _topMeasuredFor == measuredFor && _topHeight != null;
        final topScrolls =
            !known || page.maxHeight - _topHeight! - jumpHeight < boxHeight;
        // A growing keyboard or newly measured top can clip the box even
        // when Flutter has already scrolled its caret into view.
        if ((known && topScrolls && !_topScrolls) ||
            keyboardInset > _keyboardInset ||
            (keyboardInset > 0 && !known)) {
          _showTheBoxHeTypesIn(keyboardInset, boxHeight);
        }
        _keyboardInset = keyboardInset;
        _topScrolls = topScrolls;
        // In a short window the controls and rows share the viewport. Keep
        // the shortcut reachable on its own when there is still room for a set.
        final jumpScrolls =
            topScrolls &&
            (keyboardInset > 0 || page.maxHeight - jumpHeight < boxHeight);

        final measuredTop = _ReportsHeight(
          key: const ValueKey<String>('fs-workout-top'),
          onHeight: (double height) => _noteTopHeight(
            measuredFor,
            height,
            page.maxHeight - jumpHeight,
            boxHeight,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: top,
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!topScrolls) measuredTop,
            if (jump != null && !jumpScrolls) jump,
            Expanded(
              key: const ValueKey<String>('fs-workout-list'),
              // With the rows alone this is what a `ListView` of them with
              // this padding builds, and tells a screen reader.
              child: CustomScrollView(
                controller: _scroll,
                semanticChildCount: reordering ? blocks.length : rows.length,
                slivers: <Widget>[
                  if (topScrolls) SliverToBoxAdapter(child: measuredTop),
                  if (jump != null && jumpScrolls)
                    SliverToBoxAdapter(child: jump),
                  SliverPadding(
                    key: const ValueKey<String>('fs-workout-rows'),
                    padding: const EdgeInsets.fromLTRB(
                      FsSpacing.page,
                      10,
                      FsSpacing.page,
                      FsSpacing.pageBottom,
                    ),
                    sliver: reordering
                        ? SliverMainAxisGroup(
                            slivers: <Widget>[
                              // Only the short rows are counted: the list
                              // numbers them from the first.
                              SliverList(
                                delegate: SliverChildListDelegate(
                                  rows,
                                  addSemanticIndexes: false,
                                ),
                              ),
                              // Another row picked up now would end this
                              // one's way down.
                              SliverIgnorePointer(
                                ignoring: _settling != null,
                                sliver: _orderList(session!.id, blocks, colors),
                              ),
                            ],
                          )
                        : SliverList(delegate: SliverChildListDelegate(rows)),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The short rows he reorders: one for each block, dragged by its handle.
  ///
  /// Each row has the actions a screen reader offers for a list in an order,
  /// in Flutter's own words, but they are the page's ([_OrderBlock]).
  /// Flutter's would come in by [SliverReorderableList.onReorderItem], the
  /// way it also says that a dropped row is down, and the page could only
  /// guess which of the two it was told.
  Widget _orderList(
    String sessionId,
    List<List<SessionExercise>> blocks,
    FsColors colors,
  ) {
    return SliverReorderableList(
      key: _orderListKey,
      itemCount: blocks.length,
      onReorderStart: (int place) => _pickUp(place, blocks[place].first.id),
      onReorderEnd: _letGo,
      onReorderItem: (int from, int to) => _cameDown(),
      proxyDecorator: (Widget child, int index, Animation<double> animation) =>
          Material(
            color: colors.surfaceRaised,
            elevation: 6,
            shadowColor: colors.background,
            child: child,
          ),
      itemBuilder: (BuildContext context, int place) => _OrderBlock(
        key: ValueKey<String>('fs-order-block-${blocks[place].first.id}'),
        place: place,
        places: _places,
        count: blocks.length,
        block: blocks[place],
        onMove: (_Move move) =>
            _moveBy(sessionId, blocks[place].first.id, move),
        onPickMove: () => _pickMove(sessionId, blocks[place].first.id),
      ),
    );
  }

  static String _meta(int week, int day, int minutes) =>
      'Week $week · Day $day${minutes > 0 ? ' · $minutes min' : ''}';
}

/// A finished workout: when it was finished, what was done, and every
/// logged set as text. Nothing here can be edited. The prototype's
/// `drawLockedSummary`, without its PR count and share button, which are
/// later build steps. Warm-ups retain their W labels.
///
/// Its one button opens a new journal entry about the workout (record
/// `2026-12-06-journal-write-about-a-workout`, choice A). It changes
/// nothing of the workout.
class _LockedSummary extends ConsumerWidget {
  const _LockedSummary({
    super.key,
    required this.session,
    required this.onWriteAbout,
    required this.wroteAboutEntry,
  });

  final WorkoutSession session;
  final VoidCallback? onWriteAbout;

  /// The entry he has just saved about it, or null.
  final String? wroteAboutEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FsColors.of(context);
    final wrote = wroteAboutEntry;
    final wroteAboutIt =
        wrote != null && ref.watch(journalHasEntryProvider(wrote));
    final totals = session.totals;
    final finishedAt = session.finishedAtWallClock;

    return Column(
      key: const ValueKey<String>('fs-workout-locked'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        MergeSemantics(
          child: Row(
            children: <Widget>[
              FsLockMark(color: colors.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  finishedAt == null
                      ? 'Finished. Locked.'
                      : 'Finished at ${clockTime(finishedAt)}. Locked.',
                  style: FsText.bodySmall.copyWith(color: colors.textMuted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: colors.hairline),
            borderRadius: BorderRadius.circular(FsRadius.base),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: _Stat(
                    value: _thousands(totals.volumeLb),
                    label: 'lb volume',
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: colors.hairline),
                Expanded(
                  child: _Stat(
                    value: '${totals.loggedSets}',
                    label: totals.loggedSets == 1 ? 'work set' : 'work sets',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            'WORK SETS',
            semanticsLabel: 'Work sets',
            style: FsWorkoutText.summaryHead.copyWith(color: colors.highlight),
          ),
        ),
        const SizedBox(height: 4),
        for (final exercise in session.exercises)
          _SummaryExercise(exercise: exercise),
        if (onWriteAbout case final open?) ...<Widget>[
          const SizedBox(height: FsSpacing.block),
          // Its own node: without it a screen reader joins the button to the
          // "Work sets" heading above.
          Semantics(
            container: true,
            child: FsButton.ghost(
              key: const ValueKey<String>('fs-workout-write-about'),
              label: writeAboutWorkout,
              onPressed: open,
            ),
          ),
          Semantics(
            container: true,
            liveRegion: true,
            child: wroteAboutIt
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      ref.watch(journalDurableProvider)
                          ? WriteItDownText.saved
                          : WriteItDownText.savedNotKept,
                      key: const ValueKey<String>('fs-workout-wrote-about'),
                      style: FsText.bodySmall.copyWith(color: colors.textMuted),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }

  /// "12,345".
  static String _thousands(int number) {
    final digits = number.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              value,
              style: FsWorkoutText.statValue.copyWith(color: colors.text),
            ),
            FsLabelCaps(
              label,
              style: FsWorkoutText.statLabel,
              color: colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// One exercise of a finished workout: its name, then a line per logged
/// set, or "Not logged". A set entered halfway has a line too, which says
/// it was not counted and what it is missing (the maintainer's rule of
/// 2026-11-13); a set left empty has none.
class _SummaryExercise extends StatelessWidget {
  const _SummaryExercise({required this.exercise});

  final SessionExercise exercise;

  /// "Not counted: 135 lb, no reps". Null for a set that counts and for
  /// one left empty.
  String? _notCounted(SessionSet set) {
    final gap = exercise.gapOf(set);
    if (gap == null) return null;
    final unit = exercise.measure == SetMeasure.seconds ? 'seconds' : 'reps';
    final entered = gap == SetGap.reps
        ? '${FsNumberField.format(set.weightLb)} lb, no $unit'
        : '${set.reps} ${set.reps == 1 ? 'rep' : 'reps'}, no weight';
    return 'Not counted: $entered';
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final loaded = exercise.weightMode == WeightMode.required;
    final lines = <(String label, String value, bool counted)>[];
    for (var i = 0; i < exercise.sets.length; i++) {
      final set = exercise.sets[i];
      if (!exercise.isLogged(set)) {
        final notCounted = _notCounted(set);
        if (notCounted != null)
          lines.add((exercise.labelOf(set), notCounted, false));
        continue;
      }
      final String value;
      switch (exercise.measure) {
        case SetMeasure.tick:
          value = 'Done';
        case SetMeasure.seconds:
          // A weight typed with a timed set is shown as it is for reps.
          // With none, the line is the seconds alone.
          final weight = set.weightLb;
          if (weight == null || weight <= 0) {
            value = '${set.reps} sec';
          } else if (loaded) {
            value = '${set.reps} sec × ${FsNumberField.format(weight)} lb';
          } else {
            value =
                '${set.reps} sec '
                '(bodyweight + ${FsNumberField.format(weight)} lb)';
          }
        case SetMeasure.reps:
          final weight = set.weightLb;
          if (loaded && weight != null) {
            value = '${set.reps} reps × ${FsNumberField.format(weight)} lb';
          } else if (weight != null && weight > 0) {
            value =
                '${set.reps} reps '
                '(bodyweight + ${FsNumberField.format(weight)} lb)';
          } else {
            value = '${set.reps} reps (bodyweight)';
          }
      }
      lines.add((exercise.labelOf(set), value, true));
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              exercise.name,
              style: FsWorkoutText.summaryName.copyWith(color: colors.text),
            ),
            if (lines.isEmpty)
              Text(
                'Not logged',
                style: FsText.bodySmall.copyWith(color: colors.textMuted),
              )
            else
              for (final (label, value, counted) in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: MergeSemantics(
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 116,
                          child: FsLabelCaps(
                            exercise.measure == SetMeasure.tick ? '' : label,
                            style: FsWorkoutText.summaryLabel,
                            color: colors.textMuted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            value,
                            style: FsWorkoutText.summaryValue.copyWith(
                              color: counted ? colors.text : colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Asked by Finish where he picked another lift and it was not put there.
/// Pops with true to finish with the lifts the workout has; anything else
/// means go back.
class _NotSwappedDialog extends StatelessWidget {
  const _NotSwappedDialog({required this.lifts});

  final List<({String has, String picked})> lifts;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final one = lifts.length == 1;
    final body = FsWorkoutText.dialogBody.copyWith(color: colors.text);
    return FsDialog(
      title: one ? 'A lift was not changed' : 'Some lifts were not changed',
      actions: <Widget>[
        FsButton.ghost(
          key: const ValueKey<String>('fs-finish-back'),
          label: 'Go back',
          onPressed: () => Navigator.of(context).pop(false),
        ),
        FsButton(
          key: const ValueKey<String>('fs-finish-with-lift'),
          label: one ? 'Finish with ${lifts.single.has}' : 'Finish with these',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
      children: <Widget>[
        for (final (i, lift) in lifts.indexed) ...<Widget>[
          if (i > 0) const SizedBox(height: 8),
          Text(
            'You picked ${lift.picked} in place of ${lift.has}. It did not '
            'save, so this workout still has ${lift.has}.',
            style: body,
          ),
        ],
      ],
    );
  }
}

// Only the explicit confirmation can finish a session. A set selection
// returns to editing, and a dismissal returns to the same scroll position.
sealed class _FinishReply {
  const _FinishReply();
}

class _FinishAnyway extends _FinishReply {
  const _FinishAnyway();
}

class _ReviewSet extends _FinishReply {
  const _ReviewSet(this.issue);
  final SetIssue issue;
}

/// What the finish check found: sets that must be fixed first, or sets
/// that will not be counted, which he may finish without. The prototype's
/// `openFixes`, whose words are kept where every such set is blank.
///
class _FinishCheckDialog extends StatelessWidget {
  const _FinishCheckDialog({required this.check, this.emptyWorkout = false});

  final bool emptyWorkout;

  final FinishCheck check;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    void answer(_FinishReply? reply) {
      if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(reply);
      }
    }

    final hard = check.fixes.isNotEmpty;
    final list = hard ? check.fixes : check.uncounted;
    const shown = 8;

    final String title;
    final String body;
    if (hard) {
      title = 'Fix ${list.length == 1 ? 'this set' : 'these sets'} first';
      body =
          'A set with reps needs its weight before you finish. The sets to '
          'fix are outlined in red.';
    } else if (emptyWorkout) {
      title = 'Finish an empty workout?';
      body =
          'You have not added any exercises. Once finished, this workout cannot be changed or discarded.';
    } else if (check.onlyBlanks) {
      title = 'Some sets are blank';
      body =
          'These sets have nothing entered. Fill them in if you did them, '
          'or finish without them.';
    } else {
      title = 'Some sets will not be counted';
      body =
          'A set counts only with its reps or seconds. Fill them in if you '
          'did them, or finish without them.';
    }

    return FsDialog(
      tone: hard ? FsDialogTone.warning : FsDialogTone.notice,
      title: title,
      actionsInRow: !hard,
      actions: <Widget>[
        if (hard)
          FsButton(
            key: const ValueKey<String>('fs-finish-fix'),
            label: 'Fix it',
            onPressed: () => answer(_ReviewSet(check.fixes.first)),
          )
        else ...<Widget>[
          FsButton.ghost(
            key: const ValueKey<String>('fs-finish-back'),
            label: 'Go back',
            onPressed: () => answer(null),
          ),
          FsButton(
            key: const ValueKey<String>('fs-finish-anyway'),
            label: 'Finish anyway',
            onPressed: () => answer(const _FinishAnyway()),
          ),
        ],
      ],
      children: <Widget>[
        Text(
          body,
          style: FsWorkoutText.dialogBody.copyWith(color: colors.text),
        ),
        const SizedBox(height: 8),
        for (final issue in list.take(shown))
          if (!hard)
            FsChevronRow(
              key: ValueKey<String>('fs-review-set-${issue.setId}'),
              title: '• ${issue.text}',
              subtitle: '',
              semanticLabel: 'Go to ${issue.text}',
              emphasis: FsRowEmphasis.plain,
              mark: FsRowMark.chevron,
              onTap: () => answer(_ReviewSet(issue)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '• ${issue.text}',
                style: FsText.body.copyWith(color: colors.text),
              ),
            ),
        if (list.length > shown)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '• and ${list.length - shown} more',
              style: FsText.body.copyWith(color: colors.text),
            ),
          ),
      ],
    );
  }
}
