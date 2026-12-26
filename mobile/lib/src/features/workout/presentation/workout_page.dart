import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderProxyBox;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../core/time_text.dart';
import '../../../design/fs_button.dart';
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
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../application/rest_alert_keeper.dart';
import '../data/workout_library.dart';
import '../domain/exercise_order.dart';
import '../domain/prescription.dart';
import '../domain/workout_session.dart';
import 'workout_prayer_dialog.dart';
import 'workout_view_model.dart';

/// What the page says when midnight passed between opening it and tapping
/// Start: the session of the day on screen can no longer be started.
const String workoutNewDayNotice =
    'It is a new day. Open today’s workout from Train.';

/// What the page says when a change could not be stored.
const String workoutSaveFailedNotice = 'That did not save. Try again.';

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

/// The names the page keeps a change by while it is not stored. A set's
/// and an exercise's ids are in theirs, so each is told apart.
const String _startChange = 'start';
const String _finishChange = finishChange;
String _repsChange(SessionSet set) => SetChange.reps(set.id);
String _weightChange(SessionSet set) => SetChange.weight(set.id);
String _tickChange(SessionSet set) => SetChange.tick(set.id);
String _restChange(SessionExercise exercise) => 'rest:${exercise.id}';

/// Adding a set to an exercise, or removing one he added. Not a change to
/// what a set holds: nothing he entered is lost if it fails, so Finish does
/// not wait for it.
String _rowsChange(SessionExercise exercise) => rowsChange(exercise.id);

/// How the name of every change to what a set holds begins: its reps or
/// seconds, its weight, its tick. These are what a finished workout keeps,
/// so Finish waits for them; a rest timer's change is not one.
const String _setChange = SetChange.prefix;
bool _isSetChange(String change) => change.startsWith(_setChange);

/// True if something he entered in [set] is among [unsaved]: it could not
/// be stored and has not been stored since.
bool _unsavedIn(Set<String> unsaved, SessionSet set) =>
    unsaved.contains(_repsChange(set)) || unsaved.contains(_weightChange(set));

/// The largest numbers a set accepts: the prototype's limits.
const double _maxReps = 999;
const double _maxWeightLb = 2000;
const double _maxAddedWeightLb = 400;

/// One day's workout: the plan before it is started, the set rows while it
/// is in progress, and a locked summary once it is finished. The
/// prototype's `drawWorkoutPageNow`.
/// What "Finish now" on Train's "Workout in progress" card sends with the
/// address of the workout page (record `2026-12-05-workout-never-finished`,
/// choice A): the workout he tapped it for, the moment he tapped it, and a
/// token that is good for one use in this run of the app.
///
/// A route's extra can come back: a page built again from the same
/// address, or, in the web preview, the browser's Back and Forward. The
/// token makes sure a request finishes nothing a second time.
class FinishNowRequest {
  FinishNowRequest._({
    required this.day,
    required this.sessionId,
    required this.tappedAt,
    required int token,
  }) : _token = token;

  /// A new request, good for one use.
  factory FinishNowRequest.issue({
    required LocalDate day,
    required String sessionId,
    required DateTime tappedAt,
  }) {
    final token = ++_lastToken;
    _unused.add(token);
    return FinishNowRequest._(
      day: day,
      sessionId: sessionId,
      tappedAt: tappedAt,
      token: token,
    );
  }

  static int _lastToken = 0;

  /// The tokens issued in this run of the app and not used yet.
  static final Set<int> _unused = <int>{};

  /// The day of the workout: the page's day.
  final LocalDate day;

  /// The id of the workout the card showed when he tapped.
  final String sessionId;

  /// The moment of the tap on Train.
  final DateTime tappedAt;

  final int _token;

  /// True the first time it is asked, and never again, for this request or
  /// any copy of it.
  bool claim() => _unused.remove(_token);
}

class WorkoutPage extends ConsumerStatefulWidget {
  const WorkoutPage({
    super.key,
    required this.day,
    required this.onBack,
    this.finishNow,
  });

  /// The local day the page is for. A session belongs to the day it was
  /// started on.
  final LocalDate day;

  /// Returns to Train.
  final VoidCallback onBack;

  /// Set when "Finish now" on Train's "Workout in progress" card opened
  /// the page: once the workout is loaded, the page does what a tap on its
  /// own Finish button does, once. See [FinishNowRequest].
  final FinishNowRequest? finishNow;

  @override
  ConsumerState<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends ConsumerState<WorkoutPage> {
  bool _busy = false;

  /// The day it was when the page was opened.
  late final LocalDate _openedOn;

  /// What could not be stored and has not been stored since, by what was
  /// being changed: one set's reps, one exercise's rest timer, the start,
  /// the finish. The page says "That did not save" while any is left.
  final Set<String> _unsaved = <String>{};

  /// Done once every write followed so far has said whether it was stored,
  /// and [_unsaved] says so too.
  Future<void> _answered = Future<void>.value();

  /// The sets the finish check pointed at, outlined until they are fixed.
  Set<String> _needsFixing = const <String>{};

  /// True while he puts the exercises in another order: the exercises are
  /// one short row each, an exercise or a superset, which he drags by its
  /// handle. From the tap on "Reorder" until "Done".
  bool _reordering = false;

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

  /// When the phone puts the app in the background it may stop it at any
  /// moment. Every change is already on its way to the store; this waits
  /// for the last of them.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onInactive: _flush,
    onHide: _flush,
    onPause: _flush,
  );

  WorkoutViewModel get _model =>
      ref.read(workoutViewModelProvider(widget.day).notifier);

  /// The session's queue of changes, which outlives this page. Taken when
  /// the page opens, in [initState]: it is still needed when the page is
  /// left, when the ref can no longer be read.
  late final WorkoutWrites _writes;

  /// Whether [WorkoutPage.finishNow] has had its one turn.
  bool _finishedOnOpen = false;

  @override
  void initState() {
    super.initState();
    _openedOn = ref.read(todayDateProvider);
    _writes = ref.read(workoutWritesProvider);
    _writes.finishing.addListener(_finishingChanged);
    _writes.removing.addListener(_removingChanged);
    _scroll.addListener(_checkTold);
    _lifecycle;
    ref.listenManual<AsyncValue<WorkoutView>>(
      workoutViewModelProvider(widget.day),
      (AsyncValue<WorkoutView>? previous, AsyncValue<WorkoutView> next) =>
          _loaded(next.value),
      fireImmediately: true,
    );
    _opened = true;
  }

  /// Set at the end of [initState]: from then on a change to [_unsaved]
  /// is drawn.
  bool _opened = false;

  /// The id of the workout whose earlier failures this page has taken.
  String? _failuresTakenFor;

  /// The workout this page shows, as the view model holds it now, or null.
  String? get _sessionId =>
      ref.read(workoutViewModelProvider(widget.day)).value?.session?.id;

  /// Each time the page's workout is loaded or changes. The first time it
  /// shows a workout, the page takes the changes to its sets that failed
  /// after he left an earlier opening of this page, which he was never
  /// told about. Then "Finish now", if it opened the page.
  void _loaded(WorkoutView? view) {
    final session = view?.session;
    if (session != null) {
      final blocks = exerciseBlocks(session);
      _places.value = <String, int>{
        for (var i = 0; i < blocks.length; i++) blocks[i].first.id: i,
      };
    }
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
        _writes.settled(widget.day).then((_) => _takeEarlierFailures()),
      );
    }
    if (widget.finishNow != null) _finishOnceLoaded(view);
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
              c.startsWith(rowsChange('')),
        )
        .toSet()
        .difference(failed);
    if (earlier.isEmpty && stored.isEmpty) return;
    setState(() {
      _unsaved
        ..addAll(earlier)
        ..removeAll(stored);
    });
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
    if (view == null || _finishedOnOpen) return;
    _finishedOnOpen = true;
    final request = widget.finishNow!;
    if (!request.claim()) return;
    final session = view.session;
    if (session == null ||
        session.finished ||
        session.id != request.sessionId) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _finish(at: request.tappedAt, sessionId: request.sessionId);
    });
  }

  @override
  void dispose() {
    // What this page said did not save is forgotten as he leaves it. What
    // failed in the moment he left, or while the line that says so was out
    // of his sight, is not.
    _writes
      ..finishing.removeListener(_finishingChanged)
      ..removing.removeListener(_removingChanged)
      ..forgetTold(_told);
    _lifecycle.dispose();
    _scroll.dispose();
    _places.dispose();
    super.dispose();
  }

  void _flush() => unawaited(_model.flush());

  /// Records whether the last attempt at [change] was stored. True if that
  /// changes what the page has to say.
  ///
  /// A change that failed stays in [_unsaved] until a later attempt at the
  /// same thing is stored. Another change being stored does not clear it:
  /// the one that failed is still not in the store.
  bool _mark(String change, {required bool saved}) =>
      saved ? _unsaved.remove(change) : _unsaved.add(change);

  /// Follows one write of [change]: if it could not be stored, the page
  /// says so. Writes are stored in the order they were made, so the last
  /// answer for a change is the answer for what he entered last.
  void _track(String change, Future<bool> write) {
    final answer = write.then((bool saved) {
      // A second failure of the same change changes nothing on the page,
      // but it is drawn again all the same: see [_told].
      if (mounted && (_mark(change, saved: saved) || !saved)) setState(() {});
    });
    _answered = _answered.then((_) => answer);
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
    if (mounted) setState(() {});
  }

  /// True if everything he has entered for a set on this page is stored.
  ///
  /// It first waits for the changes still on their way to the store: one
  /// of them may yet fail. He can type another while it waits, so it waits
  /// until none is left.
  Future<bool> _setChangesStored() async {
    Future<void> answered;
    do {
      answered = _answered;
      await answered;
      // And for those made on an earlier opening of this page.
      await _writes.settled(widget.day);
    } while (!identical(answered, _answered));
    // One of those may have failed after that page was left: it holds
    // Finish up here as it would have there, and the page says so.
    _takeEarlierFailures();
    return !_unsaved.any(_isSetChange);
  }

  /// Removes a row he added. From the tap until it is gone, or the answer is
  /// that it stays, it takes no typing: see [WorkoutWrites.removing].
  Future<void> _removeSet(SessionExercise exercise, SessionSet set) async {
    if (_writes.removing.value.contains(set.id)) return;
    // Every box goes back to showing what is stored: the rows after this
    // one move up.
    FocusManager.instance.primaryFocus?.unfocus();
    final removal = _model.removeSet(exercise, set.id);
    _track(
      _rowsChange(exercise),
      removal.then((SetRemoval outcome) => outcome != SetRemoval.failed),
    );
    final outcome = await removal;
    if (!mounted) return;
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
      Future<void> answered;
      do {
        answered = _answered;
        await answered;
        // And those made on an earlier opening of this page: an order still
        // on its way would be undone by one made from the order before it.
        if (!mounted) return;
        await _model.flush();
        // He may have let go of another row meanwhile.
      } while (!identical(answered, _answered));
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
    final session = ref
        .read(workoutViewModelProvider(widget.day))
        .value
        ?.session;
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
    final session = ref
        .read(workoutViewModelProvider(widget.day))
        .value
        ?.session;
    final isDown = _isDown;
    _pickedUp = null;
    _isDown = false;
    if (picked == null || session == null) return;
    // Dropped where it was picked up. Nothing moves, unless a move that
    // failed has taken it from there while he held it, and he has moved
    // nothing since: a move he made meanwhile stands.
    if (insertAt == picked.place || insertAt == picked.place + 1) {
      if (picked.asked == _writes.ordersAsked(session.id)) {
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

  /// A screen reader's action on the block whose first exercise is [id]: it
  /// goes one place up or down, or to an end. It is worked out from the order
  /// the workout has now. For the quarter of a second in which a row he let
  /// go of comes down that is not the order drawn, but the block still goes
  /// the way he asked, and past one other.
  void _moveBy(String id, _Move move) {
    final session = ref
        .read(workoutViewModelProvider(widget.day))
        .value
        ?.session;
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
    final session = ref
        .read(workoutViewModelProvider(widget.day))
        .value
        ?.session;
    if (session == null || _placeOf(session, id) == to) return;
    _track(orderChange, _model.moveBlock(id, to));
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    final WorkoutLibrary library;
    try {
      library = await ref.read(workoutLibraryProvider.future);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _mark(_startChange, saved: false);
        });
      }
      return;
    }
    if (!mounted) return;
    // Decision Q11: the prayer comes first, and "Not now" starts nothing.
    final amen = await showWorkoutPrayer(context, library.prayerLines);
    if (!mounted) return;
    if (!amen) {
      setState(() => _busy = false);
      return;
    }
    final outcome = await _model.start();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _mark(_startChange, saved: outcome != StartOutcome.failed);
    });
  }

  /// Midnight passed between opening the page and Amen (FNS-004): the page
  /// was opened on its own day, a lifting day, that day is over, and
  /// nothing was started. Whether midnight came before he tapped Start,
  /// while the prayer was open, or while the page was still loading, the
  /// page says it is a new day. Read from what is true now, not kept: if
  /// the clock is set back to the day, as after a change of time zone,
  /// Start is offered again and the line goes; a clock set back to an
  /// earlier day does not make it a new day.
  bool _isNewDay(WorkoutView view) =>
      _openedOn == widget.day &&
      view.today.compareTo(widget.day) > 0 &&
      view.session == null &&
      (view.planDay?.isTrain ?? false);

  /// [at] is the finish time where Finish was tapped elsewhere ("Finish
  /// now" on Train); else it is the moment the workout is finished. With a
  /// [sessionId], as "Finish now" gives, nothing but that workout is
  /// finished.
  Future<void> _finish({DateTime? at, String? sessionId}) async {
    if (_busy) return;
    // The keyboard closes with the boxes: what the box he was in shows
    // from here on is what is stored.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _finishing = true;
    });
    try {
      await _finishNow(at: at, sessionId: sessionId);
    } finally {
      // Whichever way it ended. After a finish that was stored the boxes
      // stay closed until the page is redrawn with the summary: see
      // [_boxesClosed].
      if (mounted) setState(() => _finishing = false);
    }
  }

  /// The id of the session a finish was stored for. Its rows stay closed
  /// until the store's redraw replaces them with the summary.
  String? _finished;

  /// Whether the set boxes and ticks of [session] take nothing now.
  bool _boxesClosed(WorkoutSession session) =>
      _finishing ||
      _finished == session.id ||
      _writes.finishing.value.contains(session.id);

  Future<void> _finishNow({DateTime? at, String? sessionId}) async {
    // A workout is locked as the store holds it, so two things come first.
    // Every set he entered has to be stored: one the store does not hold
    // would be lost for good. And the check below is made on the session
    // read from the store after his last change. The copy this page draws
    // from is redrawn a moment after a write, so it can be a change behind.
    final tapped = _sessionId;
    WorkoutSession? session;
    Future<void> answered;
    do {
      final stored = await _setChangesStored();
      if (!mounted) {
        // He left before it was finished: the next opening says so.
        _writes.failedFor(tapped, _finishChange);
        return;
      }
      if (!stored) {
        // He is taken to the notice, and the box he was typing in goes
        // back to what is stored, as it does when he leaves it.
        setState(() => _busy = false);
        FocusManager.instance.primaryFocus?.unfocus();
        _toTop();
        return;
      }
      answered = _answered;
      try {
        session = await _model.storedSession();
      } catch (_) {
        // What would be locked could not be read, so nothing is finished.
        _writes.failedFor(tapped, _finishChange);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _mark(_finishChange, saved: false);
        });
        _toTop();
        return;
      }
      if (!mounted) {
        _writes.failedFor(tapped, _finishChange);
        return;
      }
      // He typed while the store was being read: wait for that too.
    } while (!identical(answered, _answered));
    if (session == null ||
        session.finished ||
        (sessionId != null && session.id != sessionId)) {
      setState(() => _busy = false);
      return;
    }
    final check = checkBeforeFinish(session);
    if (check.fixes.isNotEmpty) {
      await showFsDialog<void>(
        context,
        builder: (BuildContext context) => _FinishCheckDialog(check: check),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _needsFixing = <String>{for (final issue in check.fixes) issue.setId};
      });
      return;
    }
    if (check.uncounted.isNotEmpty) {
      final anyway = await showFsDialog<bool>(
        context,
        builder: (BuildContext context) => _FinishCheckDialog(check: check),
      );
      if (!mounted) return;
      if (anyway != true) {
        setState(() => _busy = false);
        return;
      }
    }
    final finishing = session.id;
    final saved = await _model.finish(at: at, sessionId: sessionId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _mark(_finishChange, saved: saved);
      _needsFixing = const <String>{};
      if (saved) _finished = finishing;
    });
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

  /// After a top that stood fixed has begun to scroll with the list:
  /// brings the box he is typing in into view. The box does this itself
  /// when the keyboard comes up; this is for a top that moved a frame
  /// after it. It can do nothing for a box the list no longer lays out,
  /// as after a change of text size, when every row has a new height:
  /// that box keeps the keyboard and what he typed, and he scrolls to it.
  void _showTheBoxHeTypesIn() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null ||
          focused.findAncestorStateOfType<_WorkoutPageState>() != this) {
        return;
      }
      final box = focused.findRenderObject();
      // The same margin a text field keeps around its own cursor.
      box?.showOnScreen(rect: box.paintBounds.inflate(20));
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workoutViewModelProvider(widget.day));
    final view = state.value;
    _onScreen =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _checkTold();
    final alertsOff = ref.watch(restAlertsOffProvider).value ?? false;
    final alertsLate = ref.watch(restAlertsLateProvider).value ?? false;
    final colors = FsColors.of(context);

    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(FsSpacing.page, 20, FsSpacing.page, 2),
      child: FsPageBar(
        onBack: widget.onBack,
        trailing: heroDateLine(widget.day),
      ),
    );

    if (view == null) {
      return Column(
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
                      ? 'This workout could not be loaded.'
                      : 'Loading the workout…',
                  style: FsText.body.copyWith(color: colors.text),
                ),
                if (state.hasError) ...<Widget>[
                  const SizedBox(height: 14),
                  FsButton.ghost(
                    label: 'Try again',
                    onPressed: () => _model.retry(),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    final session = view.session;
    final planDay = view.planDay;
    final workout = planDay?.workout;
    final String? meta;
    final String title;
    if (session != null) {
      meta = _meta(session.planWeek, session.planDay, session.minutes);
      title = session.title;
    } else if (planDay != null && planDay.isTrain && workout != null) {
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
      if (_isNewDay(view))
        _Notice(
          workoutNewDayNotice,
          key: const ValueKey<String>('fs-workout-new-day'),
          color: colors.highlight,
          live: true,
        ),
      if (_unsaved.isNotEmpty)
        _Notice(
          workoutSaveFailedNotice,
          key: const ValueKey<String>('fs-workout-save-failed'),
          lineKey: _failedLine,
          color: colors.danger,
          live: true,
        ),
      if (view.canStart) ...<Widget>[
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
            onPressed: _busy ? null : _start,
          ),
        ),
      ] else if (session == null &&
          (planDay?.isTrain ?? false) &&
          // The new-day line says this already, and what to do.
          !_isNewDay(view))
        _Notice(
          view.day.compareTo(view.today) < 0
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
        )
      else ...<Widget>[
        if (blocks.length > 1) ...<Widget>[
          Align(
            key: const ValueKey<String>('fs-workout-row-reorder'),
            alignment: AlignmentDirectional.centerEnd,
            child: FsButton.mini(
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
              'Drag a handle to move an exercise. A superset moves as one. '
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
                index: i,
                exercise: session.exercises[i],
                supersetLabel: i < view.supersetLabels.length
                    ? view.supersetLabels[i]
                    : null,
                lastTime: view.lastTimes[session.exercises[i].movementId],
                needsFixing: _needsFixing,
                removing: _writes.removing.value,
                unsaved: _unsaved,
                onRemove: _removeSet,
                closed: _boxesClosed(session),
                model: _model,
                track: _track,
              ),
          ], view.supersetLabels),
        if (!reordering) ...<Widget>[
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
              onPressed: _busy ? null : _finish,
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
          child: _ClockBar(session: session),
        ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints page) {
        _checkTold();
        final boxHeight = FsNumberField.heightOf(context);
        final measuredFor = (
          page.maxWidth,
          MediaQuery.textScalerOf(context),
          MediaQuery.boldTextOf(context),
        );
        final known = _topMeasuredFor == measuredFor && _topHeight != null;
        final topScrolls = !known || page.maxHeight - _topHeight! < boxHeight;
        // Only a page that had its top fixed and now has too little room,
        // not one that does not know its top's height yet.
        if (known && topScrolls && !_topScrolls) _showTheBoxHeTypesIn();
        _topScrolls = topScrolls;

        final measuredTop = _ReportsHeight(
          key: const ValueKey<String>('fs-workout-top'),
          onHeight: (double height) =>
              _noteTopHeight(measuredFor, height, page.maxHeight, boxHeight),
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
            Expanded(
              key: const ValueKey<String>('fs-workout-list'),
              // With the rows alone this is what a `ListView` of them with
              // this padding builds, and tells a screen reader.
              child: CustomScrollView(
                controller: _scroll,
                semanticChildCount: reordering ? blocks.length : rows.length,
                slivers: <Widget>[
                  if (topScrolls) SliverToBoxAdapter(child: measuredTop),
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
                                sliver: _orderList(blocks, colors),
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
  Widget _orderList(List<List<SessionExercise>> blocks, FsColors colors) {
    return SliverReorderableList(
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
        onMove: (_Move move) => _moveBy(blocks[place].first.id, move),
      ),
    );
  }

  static String _meta(int week, int day, int minutes) =>
      'Week $week · Day $day${minutes > 0 ? ' · $minutes min' : ''}';
}

/// Tells [onHeight] how tall [child] is each time it is laid out. It
/// draws [child] as it is and adds nothing a screen reader hears.
///
/// [onHeight] is called during layout: it may record the height, and must
/// leave any rebuild to a later frame.
class _ReportsHeight extends SingleChildRenderObjectWidget {
  const _ReportsHeight({super.key, required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReportsHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderReportsHeight renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderReportsHeight extends RenderProxyBox {
  _RenderReportsHeight(this.onHeight);

  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}

/// Where a screen reader's action takes a short row.
enum _Move { toStart, up, down, toEnd }

/// One short row of the list he reorders: an exercise, or the two lifts
/// of the superset as one block, with the handle he drags it by. A screen
/// reader hears its names and its place, and the ways it can be moved.
class _OrderBlock extends StatelessWidget {
  const _OrderBlock({
    super.key,
    required this.place,
    required this.places,
    required this.count,
    required this.block,
    required this.onMove,
  });

  /// Where the block is drawn among the blocks, from 0. Flutter's list gives
  /// the row its own actions by it.
  final int place;

  /// Where each block stands in the workout: what a screen reader says, and
  /// what the row can do. It differs from the place drawn only while a
  /// dropped row comes down.
  /// While he drags it and while it comes down, the row is drawn over the
  /// page and not built again with it, so it listens for its place itself.
  final ValueListenable<Map<String, int>> places;
  final int count;

  /// One exercise, or the superset's lifts in their own order.
  final List<SessionExercise> block;

  /// A screen reader's action on the row.
  final ValueChanged<_Move> onMove;

  bool get _superset => block.length > 1;

  String _spoken(int standsAt) {
    final names = _superset
        ? 'Superset: ${block.map((e) => e.name).join(', then ')}'
        : block.single.name;
    return '$names, ${standsAt + 1} of $count';
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, int>>(
        valueListenable: places,
        builder: (context, places, _) =>
            _row(context, places[block.first.id] ?? place),
      );

  Widget _row(BuildContext context, int standsAt) {
    final colors = FsColors.of(context);
    final nameStyle = FsWorkoutText.exerciseName.copyWith(color: colors.text);
    final words = WidgetsLocalizations.of(context);
    CustomSemanticsAction named(String label) =>
        CustomSemanticsAction(label: label);
    return Semantics(
      key: ValueKey<String>('fs-order-$place'),
      label: _spoken(standsAt),
      // Named as Flutter's list names its own, whose place they take: of two
      // actions with one name on a row, the inner one is kept. So what the
      // list offers by the place drawn is taken over too: asked at an end, it
      // leaves the row there.
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        if (standsAt > 0 || place > 0) ...<CustomSemanticsAction, VoidCallback>{
          named(words.reorderItemToStart): () => onMove(_Move.toStart),
          named(words.reorderItemUp): () => onMove(_Move.up),
        },
        if (standsAt < count - 1 ||
            place < count - 1) ...<CustomSemanticsAction, VoidCallback>{
          named(words.reorderItemDown): () => onMove(_Move.down),
          named(words.reorderItemToEnd): () => onMove(_Move.toEnd),
        },
      },
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.hairline),
              left: _superset
                  ? BorderSide(color: colors.accent, width: 3)
                  : BorderSide.none,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(left: _superset ? 10 : 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (_superset) ...<Widget>[
                          FsLabelCaps(
                            'Superset',
                            style: FsWorkoutText.statLabel,
                            color: colors.accent,
                          ),
                          const SizedBox(height: 6),
                        ],
                        for (var i = 0; i < block.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(height: 6),
                          if (_superset)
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
                                      'A${i + 1}',
                                      style: FsWorkoutText.setLabel.copyWith(
                                        color: colors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(block[i].name, style: nameStyle),
                                ),
                              ],
                            )
                          else
                            Text(block[i].name, style: nameStyle),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // The handle starts a drag at a touch, with no wait,
                // anywhere in its box, not only on the lines drawn in it.
                ReorderableDragStartListener(
                  key: ValueKey<String>('fs-order-handle-$place'),
                  index: place,
                  child: ColoredBox(
                    color: const Color(0x00000000),
                    child: SizedBox.square(
                      dimension: FsSizes.buttonHeight,
                      child: Center(
                        child: _HandleMark(color: colors.textMuted),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The three short lines of a drag handle.
class _HandleMark extends StatelessWidget {
  const _HandleMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(22, 16),
      painter: _HandlePainter(color: color),
    );
  }
}

class _HandlePainter extends CustomPainter {
  const _HandlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final y in <double>[1, size.height / 2, size.height - 1]) {
      canvas.drawLine(Offset(1, y), Offset(size.width - 1, y), paint);
    }
  }

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) => oldDelegate.color != color;
}

/// A small line under the title that says where things stand.
class _Notice extends StatelessWidget {
  const _Notice(
    this.text, {
    super.key,
    required this.color,
    this.live = false,
    this.lineKey,
  });

  final String text;
  final Color color;

  /// On the words themselves, for a page that must know where they stand.
  final GlobalKey? lineKey;

  /// Whether a screen reader announces the line when it appears.
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: live,
        child: Text(
          text,
          key: lineKey,
          style: FsText.bodySmall.copyWith(color: color),
        ),
      ),
    );
  }
}

/// A widget that redraws once a second while [running], for a time that
/// is worked out from stored timestamps and the app's clock.
class _EverySecond extends ConsumerStatefulWidget {
  const _EverySecond({required this.running, required this.builder});

  final bool running;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<_EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends ConsumerState<_EverySecond> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_EverySecond oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.running && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!widget.running) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, ref.watch(clockProvider).now());
}

/// The workout clock: how long the session has run, from the stored start
/// time. The prototype's `.wk-clock`.
class _ClockBar extends StatelessWidget {
  const _ClockBar({required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final finished = session.finished;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(
          top: BorderSide(color: colors.hairline),
          right: BorderSide(color: colors.hairline),
          bottom: BorderSide(color: colors.hairline),
          left: BorderSide(
            color: finished ? colors.highlight : colors.accent,
            width: 4,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: _EverySecond(
          running: !finished,
          builder: (BuildContext context, DateTime now) {
            final time = elapsedText(session.elapsedAt(now));
            return MergeSemantics(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: FsLabelCaps(
                      finished ? 'Finished in' : 'Workout time',
                      style: FsText.stat,
                      color: colors.textMuted,
                    ),
                  ),
                  Text(
                    time,
                    key: const ValueKey<String>('fs-workout-clock'),
                    style: FsWorkoutText.clock.copyWith(color: colors.text),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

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
    this.children = const <Widget>[],
  });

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
            Semantics(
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
                            borderRadius: BorderRadius.circular(FsRadius.base),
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
class _LiveExercise extends StatelessWidget {
  const _LiveExercise({
    super.key,
    required this.index,
    required this.exercise,
    required this.lastTime,
    required this.needsFixing,
    this.supersetLabel,
    required this.removing,
    required this.unsaved,
    required this.onRemove,
    required this.closed,
    required this.model,
    required this.track,
  });

  /// The exercise's place on the page, for the keys tests find rows by.
  final int index;

  final SessionExercise exercise;

  /// "A1" or "A2" if the exercise is one of the day's superset.
  final String? supersetLabel;

  /// What was logged the last time this movement was done, if ever.
  final LastTime? lastTime;

  final Set<String> needsFixing;

  /// The rows being removed, by set id: they take no typing.
  final Set<String> removing;

  /// The changes that could not be stored, as the page names them.
  final Set<String> unsaved;

  /// Called with a row he tapped Remove on.
  final void Function(SessionExercise exercise, SessionSet set) onRemove;

  /// True while the workout is being finished: the set boxes, the tick,
  /// "Add set" and "Remove" take nothing.
  final bool closed;

  final WorkoutViewModel model;

  /// Follows one write, named by what it changes.
  final void Function(String change, Future<bool> write) track;

  /// Whether Remove is offered for [set]: a row he added, with nothing
  /// entered in it as the store holds it, nothing he typed in it still
  /// unsaved, and not being removed already. The store checks the first
  /// two again when its turn comes.
  bool _offersRemove(SessionSet set) =>
      exercise.canRemove(set) &&
      !removing.contains(set.id) &&
      !_unsavedIn(unsaved, set);

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final loaded = exercise.weightMode == WeightMode.required;
    final last = exercise.measure == SetMeasure.reps ? lastTime : null;

    return _ExerciseFrame(
      name: exercise.name,
      prescription: exercise.prescription,
      supersetLabel: supersetLabel,
      children: <Widget>[
        if (last != null && last.sets.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          _LastTimeLine(last: last, loaded: loaded),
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
              index: index,
              exercise: exercise,
              onChanged: (bool ticked) => track(
                _tickChange(exercise.sets.first),
                model.setTicked(exercise.sets.first.id, ticked: ticked),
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
                  exerciseIndex: index,
                  setIndex: i,
                  exercise: exercise,
                  set: exercise.sets[i],
                  previous: last?.at(exercise.sets[i].position),
                  needsFixing: needsFixing.contains(exercise.sets[i].id),
                  onReps: (double? reps) => track(
                    _repsChange(exercise.sets[i]),
                    model.setReps(exercise.sets[i].id, reps?.round()),
                  ),
                  onWeight: (double? weight) => track(
                    _weightChange(exercise.sets[i]),
                    model.setWeight(exercise.sets[i].id, weight),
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
                      semanticLabel: 'Remove set ${i + 1}, which is empty',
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
          if (exercise.canAddSet) ...<Widget>[
            const SizedBox(height: 8),
            _Closed(
              closed: closed,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FsButton.mini(
                  key: ValueKey<String>('fs-add-set-$index'),
                  label: 'Add set',
                  semanticLabel: 'Add a set to ${exercise.name}',
                  onPressed: () =>
                      track(_rowsChange(exercise), model.addSet(exercise)),
                ),
              ),
            ),
          ],
        ],
        if (exercise.hasRestTimer)
          _RestBar(index: index, exercise: exercise, model: model, track: track)
        else ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Superset: go straight to the next exercise, no rest.',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ],
    );
  }

  /// "Target: 5 reps per set", "Target: 25 sec per set", or for ramp sets
  /// "Target: 5, then 3, then 1 rep, adding weight each set".
  static String _targetLine(SessionExercise exercise) {
    final targets = <String>[for (final set in exercise.sets) set.target];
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
  const _LastTimeLine({required this.last, required this.loaded});

  final LastTime last;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final set = last.sets.last;
    final weight = set.weightLb;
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
                'Last time · ${shortMonthAndDay(last.day)}',
                style: FsWorkoutText.statLabel,
                color: colors.textMuted,
              ),
              Text(
                '${loaded && weight != null && weight > 0 ? '${FsNumberField.format(weight)} lb × ' : ''}'
                '${set.reps} reps on your last working set',
                style: FsText.bodySmall.copyWith(color: colors.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One set: its number with last time's value under it, a box for reps or
/// seconds, a box for the weight where the lift takes one, and a mark that
/// fills once the set is logged. The prototype's `.setrow`.
class _SetRow extends StatelessWidget {
  const _SetRow({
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

  final bool needsFixing;
  final ValueChanged<double?> onReps;
  final ValueChanged<double?> onWeight;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final timed = exercise.measure == SetMeasure.seconds;
    final loaded = exercise.weightMode == WeightMode.required;
    final label = 'Set ${setIndex + 1}';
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
            child: Semantics(
              container: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // "SET" stays whole in this narrow column at the largest
                  // text sizes, in smaller letters (decision Workout-Q21).
                  FsWholeWords(
                    label.toUpperCase(),
                    semanticsLabel: label,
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
                      key: ValueKey<String>('fs-last-$exerciseIndex-$setIndex'),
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
              invalid: needsFixing && !hasReps,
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
                invalid: needsFixing && set.weightLb == null,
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
      exercise.sets.map((SessionSet s) => s.target).toSet().length > 1;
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
    required this.exercise,
    required this.onChanged,
  });

  final int index;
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
            child: Text(
              'DONE?',
              semanticsLabel: 'Done?',
              style: FsWorkoutText.setLabel.copyWith(color: colors.textMuted),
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
                  color: ticked ? colors.accent : colors.hairline,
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

/// The rest timer under an exercise: the time left, 15 seconds less or
/// more, start or pause, and reset. The prototype's `restBar`.
///
/// The time is worked out from the instant stored when the timer was
/// started, so it is right after the app was closed and opened again. It
/// makes no sound in this build step.
class _RestBar extends StatelessWidget {
  const _RestBar({
    required this.index,
    required this.exercise,
    required this.model,
    required this.track,
  });

  final int index;
  final SessionExercise exercise;
  final WorkoutViewModel model;
  final void Function(String change, Future<bool> write) track;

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
            builder: (BuildContext context, DateTime now) {
              final rest = exercise.restAt(now.toUtc());
              final time = rest.over ? 'GO' : minutesAndSeconds(rest.left);
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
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
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-less-$index'),
                    label: '−15',
                    semanticLabel: 'Subtract 15 seconds',
                    onPressed: () => track(
                      change,
                      model.adjustRest(exercise, -restStepSeconds),
                    ),
                  ),
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-more-$index'),
                    label: '+15',
                    semanticLabel: 'Add 15 seconds',
                    onPressed: () => track(
                      change,
                      model.adjustRest(exercise, restStepSeconds),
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
                      rest.running
                          ? model.pauseRest(exercise)
                          : model.startRest(exercise),
                    ),
                  ),
                  FsButton.mini(
                    key: ValueKey<String>('fs-rest-reset-$index'),
                    label: 'Reset',
                    semanticLabel: 'Reset the rest timer',
                    onPressed: () => track(change, model.resetRest(exercise)),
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

/// A finished workout: when it was finished, what was done, and every
/// logged set as text. Nothing here can be edited. The prototype's
/// `drawLockedSummary`, without its PR count and share button, which are
/// later build steps, and without warm-up sets, which are not logged.
class _LockedSummary extends StatelessWidget {
  const _LockedSummary({super.key, required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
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
        if (notCounted != null) lines.add(('Set ${i + 1}', notCounted, false));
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
      lines.add(('Set ${i + 1}', value, true));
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

/// What the finish check found: sets that must be fixed first, or sets
/// that will not be counted, which he may finish without. The prototype's
/// `openFixes`, whose words are kept where every such set is blank.
///
/// Pops with true for "Finish anyway"; anything else means go back.
class _FinishCheckDialog extends StatelessWidget {
  const _FinishCheckDialog({required this.check});

  final FinishCheck check;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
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
            onPressed: () => Navigator.of(context).pop(false),
          )
        else ...<Widget>[
          FsButton.ghost(
            key: const ValueKey<String>('fs-finish-back'),
            label: 'Go back',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          FsButton(
            key: const ValueKey<String>('fs-finish-anyway'),
            label: 'Finish anyway',
            onPressed: () => Navigator.of(context).pop(true),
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
