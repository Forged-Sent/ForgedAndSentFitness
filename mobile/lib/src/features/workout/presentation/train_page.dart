import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show FocusSemanticEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../app/shell_destinations.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../core/time_text.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_chevron_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../../challenges/presentation/challenge_guide_sheet.dart';
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../data/workout_library.dart';
import '../domain/workout_session.dart';
import 'workout_prayer_dialog.dart';
import 'move_day_dialog.dart';
import 'store_bound_workout_route.dart';
import 'train_view_model.dart';
import 'workout_view_model.dart'
    show
        ownNameTooLongNotice,
        sessionByIdProvider,
        weekChangedNotice,
        workoutsFinishingProvider;
import 'workout_page.dart' show FinishNowRequest;

/// What the "Workout in progress" card says when a discard could not be
/// stored.
const String trainDiscardFailedNotice =
    'That did not discard. Your workout is still here. Try again.';

/// The same for a workout of [day] that has no card on Train.
String trainDiscardFailedNoticeOf(LocalDate day) =>
    'Your workout of ${heroDateLine(day)} did not discard. It is still there.';

/// What Train says when the workout was finished before the discard.
const String trainDiscardFinishedNotice =
    'This workout was finished first, so it was kept.';

/// Train: today's session and this week, Monday to Sunday.
///
/// The prototype's `drawTrain`, `drawDayWorkout` and `drawWeek`. Its
/// challenge guide is read-only. Attempts, the calendar strip, charts
/// and plan setup have their own requirements.
class TrainPage extends ConsumerWidget {
  const TrainPage({
    super.key,
    required this.onOpenWorkout,
    required this.onOpenSession,
    required this.onFinishWorkout,
  });

  /// Opens the workout page of one day.
  final ValueChanged<LocalDate> onOpenWorkout;

  /// Opens one workout of a day by its id, when Train lists that day's
  /// workouts one by one ([TrainDay.listsWorkouts]).
  final void Function(LocalDate day, String sessionId) onOpenSession;

  /// Opens the request's workout by its id and taps its Finish for him:
  /// "Finish now" on the "Workout in progress" card. The page then
  /// finishes it, or asks first, exactly as its own Finish button does.
  final ValueChanged<FinishNowRequest> onFinishWorkout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discarding = ref.watch(workoutBeingDiscardedProvider);
    // The bundled program stays readable even while the plan is unavailable.
    final guide = Builder(
      key: const ValueKey<String>('fs-challenge-link'),
      builder: (anchor) => FsChevronRow(
        key: const ValueKey<String>('fs-challenge-guide'),
        title: 'Weekly challenges',
        subtitle: 'Browse Family, Iron and Endure by week',
        mark: FsRowMark.chevron,
        onTap: () async {
          await showChallengeGuide(anchor);
          // A slow plan read may have inserted the whole week above the
          // link while the guide was open. Return to the control he used.
          if (!anchor.mounted ||
              !TickerMode.valuesOf(anchor).enabled ||
              ModalRoute.of(anchor)?.isCurrent != true) {
            return;
          }
          // Train has its own navigator. A root route can cover the
          // entire shell while Train is still current inside its tab.
          final shell = ModalRoute.of(Navigator.of(anchor).context);
          if (shell != null && !shell.isCurrent) return;
          await Scrollable.ensureVisible(
            anchor,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        },
      ),
    );
    final state = ref.watch(trainViewModelProvider);
    final today = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    final owner = store;
    // During a refresh, keep only this store's previous view on screen.
    final view = identical(state.value?.store, owner) ? state.value : null;
    final personal = ref.watch(trainPersonalWorkoutsProvider(owner));
    final discarded = ref.watch(discardedSessionsProvider);
    final personalSessions = [
      for (final session in personal.value ?? const <WorkoutSummary>[])
        if (session.ownerId == owner.ownerId &&
            (session.day == today || !session.finished) &&
            !discarded.contains(session.id))
          session,
    ];
    final carriedOver = view?.carriedOver;
    final carried = discarded.contains(carriedOver?.id) ? null : carriedOver;
    final personalIds = <String>{
      if (carried != null && carried.isOwn) carried.id,
      for (final session in personalSessions) session.id,
      ...discarded,
    };
    bool active() =>
        context.mounted && identical(store, ref.read(localStoreProvider));

    void goWorkout(LocalDate day) {
      if (active()) onOpenWorkout(day);
    }

    void goSession(LocalDate day, String id) {
      if (active()) onOpenSession(day, id);
    }

    void retry() {
      if (!active()) return;
      final current = ref.read(trainViewModelProvider);
      if (!current.isLoading && current.hasError) {
        ref.read(trainViewModelProvider.notifier).retry();
      }
    }

    final destination = ShellDestinations.train;
    // A discard that did not happen is said on the workout's card. It is
    // said here if that card is not there: the workout was finished first, or
    // the phone's date went back to its day or before it. It is said for as
    // long as the workout is still there and not finished.
    final problem = ref.watch(discardProblemProvider);
    final named = problem == null
        ? null
        : ref.watch(sessionByIdProvider(problem.sessionId)).value;
    final problemHere =
        problem != null &&
        problem.sessionId != carried?.id &&
        (problem.result == DiscardResult.finished ||
            (named != null &&
                named.ownerId == owner.ownerId &&
                !named.finished));

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        FsHeroHeader(
          kicker: destination.kicker,
          title: destination.title,
          actions: destination.actions,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            FsSpacing.block,
            FsSpacing.page,
            FsSpacing.pageBottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (view == null)
                !state.isLoading && state.hasError
                    ? _LoadFailedCard(onRetry: retry)
                    : const _LoadingCard()
              else ...<Widget>[
                if (problemHere) ...<Widget>[
                  FsCard(
                    child: _DiscardProblemLine(
                      problem.result,
                      elsewhere: problem.sessionId == view.todaySession?.id
                          ? null
                          : problem.day,
                    ),
                  ),
                  const SizedBox(height: FsSpacing.block),
                ],
                if (carried != null) ...<Widget>[
                  _CarriedOverCard(
                    key: ValueKey((store, 'carried-over')),
                    store: store,
                    session: carried,
                    seen: view.carriedOverSeen,
                    // By its id, so it is this workout that opens.
                    onOpen: () => goSession(carried.day, carried.id),
                    onFinishNow: onFinishWorkout,
                  ),
                  const SizedBox(height: FsSpacing.block),
                ],
                _TodayCard(
                  view: view,
                  // A day that holds one workout opens it by its id, so
                  // another arriving later is never the one opened.
                  onOpen: () => view.todaySessions.length == 1
                      ? goSession(view.today.date, view.todaySessions.single.id)
                      : goWorkout(view.today.date),
                  onOpenSession: (String id) => goSession(view.today.date, id),
                  discarding: discarding,
                ),
              ],
              const SizedBox(height: FsSpacing.block),
              _MyWorkouts(
                key: ObjectKey(owner),
                today: today,
                sessions: [
                  for (final session in personalSessions)
                    if (session.id != carried?.id) session,
                ],
                loadFailed: personal.hasError,
                onOpen: goSession,
              ),
              if (view != null) ...<Widget>[
                const SizedBox(height: FsSpacing.block),
                _WeekCard(
                  key: _WeekKey(store),
                  view: view,
                  onOpenWorkout: goWorkout,
                  onOpenSession: goSession,
                  discarding: discarding,
                  personalIds: personalIds,
                ),
                if (view.earlier.isNotEmpty)
                  _OtherDaysCard(
                    key: const ValueKey<String>('fs-train-earlier'),
                    title: 'Earlier days',
                    indexMonths: true,
                    days: view.earlier,
                    rowKey: 'fs-earlier-workout',
                    onOpenSession: goSession,
                    discarding: discarding,
                    personalIds: personalIds,
                  ),
                if (view.later.isNotEmpty)
                  _OtherDaysCard(
                    key: const ValueKey<String>('fs-train-later'),
                    title: 'Later days',
                    days: view.later,
                    rowKey: 'fs-later-workout',
                    onOpenSession: goSession,
                    discarding: discarding,
                    personalIds: personalIds,
                  ),
              ],
              const SizedBox(height: FsSpacing.block),
              guide,
            ],
          ),
        ),
      ],
    );
  }
}

/// Today's personal sessions and the others he can still continue.
class _MyWorkouts extends ConsumerStatefulWidget {
  const _MyWorkouts({
    super.key,
    required this.today,
    required this.sessions,
    required this.loadFailed,
    required this.onOpen,
  });
  final LocalDate today;
  final List<WorkoutSummary> sessions;
  final bool loadFailed;
  final void Function(LocalDate, String) onOpen;
  @override
  ConsumerState<_MyWorkouts> createState() => _MyWorkoutsState();
}

class _MyWorkoutsState extends ConsumerState<_MyWorkouts> {
  bool _busy = false;
  String? _error;
  Object? _startRequest;
  Object? _ownDialogRequest;
  bool _savingStart = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false) {
      if (_startRequest != null && !_savingStart) _busy = false;
      _startRequest = null;
    }
  }

  bool _startIsCurrent(Object request, LocalStore owner) =>
      mounted &&
      identical(_startRequest, request) &&
      identical(ref.read(localStoreProvider), owner) &&
      TickerMode.valuesOf(context).enabled &&
      ModalRoute.isCurrentOf(context) == true &&
      !Navigator.of(context, rootNavigator: true).canPop();

  Future<void> _start(LocalStore owner) async {
    if (!mounted ||
        !identical(owner, ref.read(localStoreProvider)) ||
        _busy ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) != true ||
        Navigator.of(context, rootNavigator: true).canPop())
      return;
    final request = Object();
    _startRequest = request;
    final root = Navigator.of(context, rootNavigator: true);
    void watchRoot(Duration _) {
      if (!mounted || !identical(_startRequest, request)) return;
      if (!identical(_ownDialogRequest, request) && root.canPop()) {
        _startRequest = null;
        if (!_savingStart) setState(() => _busy = false);
        return;
      }
      // Route transitions schedule their own frames; do not force frames
      // merely to watch a read or save whose completion time is unknown.
      WidgetsBinding.instance.addPostFrameCallback(watchRoot);
    }

    WidgetsBinding.instance.addPostFrameCallback(watchRoot);
    setState(() {
      _busy = true;
      _error = null;
    });
    var saving = false;
    try {
      _ownDialogRequest = request;
      final name = await showFsDialog<String>(
        context,
        builder: (_) =>
            StoreBoundWorkoutRoute(store: owner, child: const _NameWorkout()),
      );
      if (identical(_ownDialogRequest, request)) _ownDialogRequest = null;
      if (!_startIsCurrent(request, owner) || name == null) return;
      final library = await ref.read(workoutLibraryProvider.future);
      if (!_startIsCurrent(request, owner)) return;
      _ownDialogRequest = request;
      final amen = await showFsDialog<bool>(
        context,
        builder: (_) => StoreBoundWorkoutRoute(
          store: owner,
          child: WorkoutPrayerDialog(lines: library.prayerLines),
        ),
      );
      if (identical(_ownDialogRequest, request)) _ownDialogRequest = null;
      if (!_startIsCurrent(request, owner) || amen != true) return;
      saving = true;
      _savingStart = true;
      final session = await ref
          .read(trainViewModelProvider.notifier)
          .startOwn(name, owner);
      if (_startIsCurrent(request, owner)) {
        widget.onOpen(session.day, session.id);
      }
    } catch (_) {
      // Leaving Train cancels navigation. A save already attempted still
      // owes this store an answer when he comes back.
      if (saving
          ? mounted && identical(ref.read(localStoreProvider), owner)
          : _startIsCurrent(request, owner)) {
        setState(
          () => _error =
              'Could not open the workout. Check your workouts before trying again.',
        );
      }
    } finally {
      if (identical(_ownDialogRequest, request)) _ownDialogRequest = null;
      final ownsBusy = identical(_startRequest, request) || saving;
      if (identical(_startRequest, request)) _startRequest = null;
      if (saving) _savingStart = false;
      if (mounted && ownsBusy) setState(() => _busy = false);
    }
  }

  Future<void> _discard(WorkoutSummary session, LocalStore owner) async {
    if (!mounted ||
        _busy ||
        !identical(owner, ref.read(localStoreProvider)) ||
        !widget.sessions.any(
          (current) =>
              current.id == session.id &&
              current.ownerId == owner.ownerId &&
              !current.finished,
        ) ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) != true ||
        Navigator.of(context, rootNavigator: true).canPop())
      return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final confirmed = await showFsDialog<bool>(
        context,
        builder: (_) => StoreBoundWorkoutRoute(
          store: owner,
          child: _DiscardDialog(store: owner, session: session),
        ),
      );
      if (!mounted ||
          confirmed != true ||
          !identical(owner, ref.read(localStoreProvider)) ||
          !TickerMode.valuesOf(context).enabled ||
          ModalRoute.isCurrentOf(context) != true ||
          Navigator.of(context, rootNavigator: true).canPop() ||
          ref.read(workoutsFinishingProvider).contains(session.id)) {
        return;
      }
      // The row may have left the list because Finish won the race.
      // Recheck the confirmed ID in this store to report that outcome.
      final result = await ref
          .read(trainViewModelProvider.notifier)
          .discardOwn(session, owner);
      if (!mounted || !identical(owner, ref.read(localStoreProvider))) return;
      setState(() {
        _error = switch (result) {
          DiscardResult.failed => trainDiscardFailedNotice,
          DiscardResult.finished => trainDiscardFinishedNotice,
          DiscardResult.discarded => null,
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final discarding = ref.watch(workoutBeingDiscardedProvider);
    final finishing = ref.watch(workoutsFinishingProvider);
    final owner = ref.watch(localStoreProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.sessions.isNotEmpty)
          FsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.sessions.any((session) => session.day != widget.today)
                      ? 'My workouts'
                      : 'My workouts today',
                  style: FsText.body.copyWith(color: FsColors.of(context).text),
                ),
                for (final session in widget.sessions) ...[
                  FsChevronRow(
                    key: ValueKey<String>('fs-own-${session.id}'),
                    title: session.title,
                    subtitle: [
                      if (session.day != widget.today)
                        heroDateLine(session.day),
                      clockTime(session.startedAtWallClock),
                      session.finished ? 'Finished' : 'In progress',
                    ].join(' · '),
                    mark: session.finished
                        ? FsRowMark.check
                        : FsRowMark.chevron,
                    onTap: discarding == session.id
                        ? null
                        : () => widget.onOpen(session.day, session.id),
                  ),
                  if (!session.finished)
                    Align(
                      alignment: Alignment.centerRight,
                      child: FsButton.mini(
                        key: ValueKey<String>('fs-own-discard-${session.id}'),
                        label: 'Discard',
                        semanticLabel: 'Discard ${session.title}',
                        onPressed:
                            _busy ||
                                discarding != null ||
                                finishing.contains(session.id)
                            ? null
                            : () => _discard(session, owner),
                      ),
                    ),
                ],
              ],
            ),
          ),
        if (widget.loadFailed)
          FsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your personal workouts could not be loaded.'),
                FsButton.ghost(
                  label: 'Try again',
                  semanticLabel: 'Retry loading personal workouts',
                  onPressed: () =>
                      ref.invalidate(trainPersonalWorkoutsProvider),
                ),
              ],
            ),
          ),
        if (_error case final message?)
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: FsText.body.copyWith(color: FsColors.of(context).text),
            ),
          ),
        FsButton.ghost(
          key: const ValueKey<String>('fs-own-start'),
          label: 'Add your own workout',
          onPressed: _busy ? null : () => _start(owner),
        ),
      ],
    );
  }
}

class _NameWorkout extends StatefulWidget {
  const _NameWorkout();
  @override
  State<_NameWorkout> createState() => _NameWorkoutState();
}

class _NameWorkoutState extends State<_NameWorkout> {
  String _name = '';

  bool get _tooLong => _name.runes.length > ownNameLimit;

  @override
  Widget build(BuildContext context) => FsDialog(
    title: 'Add your own workout',
    children: [
      Text(
        'This workout stays on this device and leaves your plan and Today’s box unchanged.',
        style: FsText.body.copyWith(color: FsColors.of(context).text),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey<String>('fs-own-name'),
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        style: FsText.body.copyWith(color: FsColors.of(context).text),
        decoration: InputDecoration(
          labelText: 'Workout name',
          border: const OutlineInputBorder(),
          errorText: _tooLong ? ownNameTooLongNotice : null,
          errorMaxLines: 4,
        ),
        onChanged: (text) => setState(() => _name = cleanWorkoutName(text)),
      ),
    ],
    actions: [
      FsButton(
        key: const ValueKey<String>('fs-own-next'),
        label: 'Continue',
        onPressed: _name.isEmpty || _tooLong
            ? null
            : () => Navigator.of(context).pop(_name),
      ),
      FsButton.ghost(
        label: 'Cancel',
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

/// A workout begun on an earlier day and still open, with the way back
/// into it. This is what lets a session started before midnight be
/// finished after it (review finding U2).
///
/// Under the row, two buttons end it from here (the maintainer's decision
/// of 2026-12-12, record `2026-12-05-workout-never-finished`, choice A):
/// "Finish now" finishes it through the workout page's own Finish, which
/// counts it on the day he started, and "Discard" deletes it with its sets
/// once he confirms. If he taps neither, the card stays.
class _CarriedOverCard extends ConsumerStatefulWidget {
  const _CarriedOverCard({
    super.key,
    required this.store,
    required this.session,
    required this.seen,
    required this.onOpen,
    required this.onFinishNow,
  });

  final LocalStore store;
  final WorkoutSession session;

  /// The week the card is drawn from: a discard is made on it.
  final WeekSeen? seen;
  final VoidCallback onOpen;
  final ValueChanged<FinishNowRequest> onFinishNow;

  @override
  ConsumerState<_CarriedOverCard> createState() => _CarriedOverCardState();
}

class _CarriedOverCardState extends ConsumerState<_CarriedOverCard> {
  bool _active(WorkoutSession session) =>
      mounted &&
      identical(widget.store, ref.read(localStoreProvider)) &&
      widget.session.id == session.id;

  /// "Finish now": a request for this workout, at the moment of the tap.
  void _finishNow(WorkoutSession session) {
    if (!_active(session) ||
        ref.read(workoutBeingDiscardedProvider) != null ||
        ref.read(workoutsFinishingProvider).contains(session.id)) {
      return;
    }
    widget.onFinishNow(
      FinishNowRequest.issue(
        store: widget.store,
        day: session.day,
        sessionId: session.id,
        tappedAt: ref.read(clockProvider).now(),
      ),
    );
  }

  Future<void> _discard(WorkoutSession session, WeekSeen? seen) async {
    if (!_active(session) ||
        ref.read(workoutBeingDiscardedProvider) != null ||
        ref.read(workoutsFinishingProvider).contains(session.id)) {
      return;
    }
    final store = widget.store;
    // Keep the displayed store even if its card goes away while asking.
    final train = ref.read(trainViewModelProvider.notifier);
    final sure = await showFsDialog<bool>(
      context,
      builder: (context) => TrainStoreDialog(
        store: store,
        child: _DiscardDialog(store: store, session: session.summary),
      ),
    );
    // Finishing can remove this card while the dialog is up. The model
    // checks its original store and any in-flight finish before discarding.
    if (sure == true) await train.discard(store, session, seen);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final session = widget.session;
    final problem = ref.watch(discardProblemProvider);
    final failed = problem?.sessionId == session.id;
    final seen = widget.seen;
    // From his "Discard" in the question until the store answers, neither
    // button takes a tap, nor the row.
    final discarding = ref.watch(workoutBeingDiscardedProvider) != null;
    // From his Finish on the workout's page until the store answers,
    // neither ending is offered. The row still opens its page.
    final ending =
        discarding || ref.watch(workoutsFinishingProvider).contains(session.id);
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FsLabelCaps('Workout in progress', color: colors.highlight),
          const SizedBox(height: 4),
          Text(
            'You started this on ${heroDateLine(session.day)} and have not '
            'finished it.',
            style: FsText.body.copyWith(color: colors.text),
          ),
          const SizedBox(height: 12),
          FsChevronRow(
            key: const ValueKey<String>('fs-train-carried-over'),
            title: session.title,
            subtitle:
                'Started ${clockTime(session.startedAtWallClock)} · '
                'Tap to continue',
            mark: FsRowMark.chevron,
            // Not while it is being deleted: nothing is typed into a
            // workout that is about to go.
            onTap: discarding ? null : widget.onOpen,
          ),
          const SizedBox(height: 12),
          _SideBySideOrStacked(
            first: FsButton(
              key: const ValueKey<String>('fs-train-finish-now'),
              label: 'Finish now',
              semanticLabel: 'Finish this workout now',
              onPressed: ending ? null : () => _finishNow(session),
            ),
            second: FsButton.ghost(
              key: const ValueKey<String>('fs-train-discard'),
              label: 'Discard',
              semanticLabel: 'Discard this workout',
              onPressed: ending ? null : () => _discard(session, seen),
            ),
            labels: const <String>['Finish now', 'Discard'],
          ),
          Semantics(
            liveRegion: true,
            child: failed
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _DiscardProblemText(problem!.result),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Why his "Discard" did not happen, in words.
class _DiscardProblemText extends StatelessWidget {
  const _DiscardProblemText(this.result, {this.elsewhere});

  final DiscardResult result;

  /// The workout's day, where no card on Train shows the workout.
  final LocalDate? elsewhere;

  @override
  Widget build(BuildContext context) => Text(
    result == DiscardResult.finished
        ? trainDiscardFinishedNotice
        : elsewhere != null
        ? trainDiscardFailedNoticeOf(elsewhere!)
        : trainDiscardFailedNotice,
    key: const ValueKey<String>('fs-train-discard-failed'),
    style: FsText.bodySmall.copyWith(
      color: FsColors.of(context).danger,
      fontWeight: FontWeight.w600,
    ),
  );
}

/// The same on Train itself, once the workout's card is gone: its own stop
/// for a screen reader, which reads it out.
class _DiscardProblemLine extends StatelessWidget {
  const _DiscardProblemLine(this.result, {this.elsewhere});

  final DiscardResult result;
  final LocalDate? elsewhere;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: _DiscardProblemText(result, elsewhere: elsewhere),
  );
}

/// Two buttons side by side, each half the width, where every word of
/// both [labels] fits on one line in its half; else one under the other,
/// each the full width, so that no word is broken at the largest text
/// sizes.
class _SideBySideOrStacked extends StatelessWidget {
  const _SideBySideOrStacked({
    required this.first,
    required this.second,
    required this.labels,
  });

  final Widget first;
  final Widget second;

  /// The words on the two buttons, as the buttons are given them.
  final List<String> labels;

  /// The space between the two buttons.
  static const double _gap = 10;

  /// The room a button keeps on each side of its words.
  static const double _sidePadding = 18;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final half = (constraints.maxWidth - _gap) / 2 - 2 * _sidePadding;
        final fits = labels.every(
          (String label) => _oneLine(context, label.toUpperCase()) <= half,
        );
        if (fits) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: first),
              const SizedBox(width: _gap),
              Expanded(child: second),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            first,
            const SizedBox(height: _gap),
            second,
          ],
        );
      },
    );
  }

  /// How wide [text] is on one line in a button's letters at the text
  /// size of [context].
  static double _oneLine(BuildContext context, String text) {
    var style = DefaultTextStyle.of(context).style.merge(FsText.button);
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

/// The question before Discard. Pops with true for "Discard"; anything
/// else, Android back included, keeps the workout.
class _DiscardDialog extends ConsumerWidget {
  const _DiscardDialog({required this.store, required this.session});

  final LocalStore store;
  final WorkoutSummary session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FsColors.of(context);
    final body = FsText.body.copyWith(color: colors.text);
    void answer(bool discard) {
      if (context.mounted &&
          identical(store, ref.read(localStoreProvider)) &&
          ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).pop(discard);
      }
    }

    return FsDialog(
      tone: FsDialogTone.warning,
      title: 'Discard this workout?',
      actions: <Widget>[
        FsButton(
          key: const ValueKey<String>('fs-discard-confirm'),
          label: 'Discard',
          onPressed: () => answer(true),
        ),
        FsButton.ghost(
          key: const ValueKey<String>('fs-discard-keep'),
          label: 'Keep it',
          onPressed: () => answer(false),
        ),
      ],
      children: <Widget>[
        Text(
          '${session.title}, started on ${heroDateLine(session.day)}.',
          style: body,
        ),
        const SizedBox(height: 8),
        Text(
          'Every set you logged in it is deleted from this phone and cannot '
          'be brought back. Nothing of it is counted.',
          style: body,
        ),
      ],
    );
  }
}

/// "Core · 45 min" of a stored workout.
String _about(WorkoutSession session) =>
    '${session.sessionType} · ${session.minutes} min';

/// Today: the date, where the day stands, and the session to open. The
/// prototype's `.day-panel`.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.view,
    required this.onOpen,
    required this.onOpenSession,
    required this.discarding,
  });

  final TrainView view;
  final VoidCallback onOpen;
  final ValueChanged<String> onOpenSession;

  /// The id of the workout being discarded, whose row opens nothing. It can
  /// be one of today's: the phone's date can go back while it is on its way.
  final String? discarding;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final today = view.today;
    final session = view.todaySession;

    final String state;
    if (session != null && session.finished) {
      state = 'Finished · Tap to view';
    } else if (session != null) {
      state = 'In progress · Tap to continue';
    } else {
      state = 'Tap to open';
    }
    final detail = session == null
        ? '${today.detail} · $state'
        : '${_about(session)} · $state';

    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: FsLabelCaps(
              heroDateLine(today.date),
              style: FsWorkoutText.dayTitle,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 2),
          FsLabelCaps(
            view.status,
            key: const ValueKey<String>('fs-train-status'),
            style: FsWorkoutText.status,
            color: today.done ? colors.accent : colors.text,
          ),
          if (!view.durable) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              notSavedNotice,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
          ],
          const SizedBox(height: 12),
          if (today.listsWorkouts) ...<Widget>[
            // A day with more than one workout (W1), or one on a day the
            // plan does not train: each opens by its id.
            Text(
              view.todaySessions.length == 1
                  ? 'This day has 1 workout.'
                  : 'This day has ${view.todaySessions.length} workouts.',
              key: const ValueKey<String>('fs-train-more-than-one'),
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
            for (final session in view.todaySessions) ...<Widget>[
              const SizedBox(height: 8),
              FsChevronRow(
                key: ValueKey<String>('fs-train-workout-${session.id}'),
                title: session.title,
                subtitle:
                    'Started ${clockTime(session.startedAtWallClock)} · '
                    '${session.finished ? 'Finished · Tap to view' : 'In progress · Tap to continue'}',
                mark: session.finished ? FsRowMark.check : FsRowMark.chevron,
                onTap: session.id == discarding
                    ? null
                    : () => onOpenSession(session.id),
              ),
            ],
          ] else if (today.opens)
            FsChevronRow(
              key: const ValueKey<String>('fs-train-today'),
              title: session?.title ?? today.title,
              subtitle: detail,
              mark: today.done ? FsRowMark.check : FsRowMark.chevron,
              onTap: discarding != null && session?.id == discarding
                  ? null
                  : onOpen,
            )
          else
            Text(
              view.message ?? '',
              key: const ValueKey<String>('fs-train-message'),
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
          // The optional fourth day while it is off (record
          // `2026-12-05-rest-day-activity`, choice A): the card still says
          // "Rest day" and its line; under the line, the day's workout is
          // offered quietly, and once started it is the row to go back in.
          if (today.optionalOff && session == null) ...<Widget>[
            const SizedBox(height: 8),
            // A node of its own, so a screen reader offers the button by
            // itself and not the whole card as one button.
            Semantics(
              container: true,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FsButton.mini(
                  key: const ValueKey<String>('fs-train-optional-workout'),
                  label: 'Do the optional workout',
                  onPressed: onOpen,
                ),
              ),
            ),
          ] else if (today.optionalOff &&
              !today.listsWorkouts &&
              view.todaySessions.length == 1) ...<Widget>[
            const SizedBox(height: 12),
            FsChevronRow(
              key: const ValueKey<String>('fs-train-today'),
              title: session!.title,
              // The session's own kind and length: the plan's line for
              // the day says only that the day is off.
              subtitle:
                  '${session.sessionType} · ${session.minutes} min · $state',
              mark: FsRowMark.chevron,
              onTap: session.id == discarding ? null : onOpen,
            ),
          ],
        ],
      ),
    );
  }
}

// My workouts and Your week can be siblings for the same store.
// Scope identity to this card so a store switch still resets its state.
class _WeekKey extends ObjectKey {
  const _WeekKey(super.value);
}

/// "Your week": one row per day, Monday to Sunday. The prototype's
/// `drawWeek`, with "Move" on each day he can trade and "Reset week" while
/// there is a trade to put back.
class _WeekCard extends ConsumerStatefulWidget {
  const _WeekCard({
    super.key,
    required this.view,
    required this.onOpenWorkout,
    required this.onOpenSession,
    required this.discarding,
    required this.personalIds,
  });

  final TrainView view;
  final ValueChanged<LocalDate> onOpenWorkout;
  final void Function(LocalDate day, String sessionId) onOpenSession;

  /// The id of the workout being discarded: its row opens nothing until the
  /// store answers.
  final String? discarding;
  final Set<String> personalIds;

  @override
  ConsumerState<_WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends ConsumerState<_WeekCard> {
  bool _resetting = false;
  String? _failed;
  final GlobalKey _failedLine = GlobalKey();

  bool _active(TrainView view) =>
      mounted && identical(view.store, ref.read(localStoreProvider));

  /// [view] is the week the button he taps was drawn with.
  Future<void> _reset(TrainView view) async {
    if (!_active(view) || _resetting) return;
    setState(() {
      _resetting = true;
      _failed = null;
    });
    final result = await ref
        .read(trainViewModelProvider.notifier)
        .resetWeek(view.store, view.seen, view.week.first.date);
    if (!_active(view)) return;
    setState(() {
      _resetting = false;
      _failed = switch (result) {
        WeekChange.stored => null,
        WeekChange.refused => 'These days can no longer be put back.',
        WeekChange.changed => weekChangedNotice,
        WeekChange.failed => 'The week was not reset. Try again.',
      };
    });
    if (_failed != null) bringIntoView(_failedLine);
  }

  Future<void> _move(TrainView view, TrainDay day) async {
    if (!_active(view) || _resetting) return;
    setState(() => _failed = null);
    final changed = await showMoveDayDialog(context, day.date, view);
    if (!_active(view) || !changed) return;
    setState(() => _failed = weekChangedNotice);
    bringIntoView(_failedLine);
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final onOpenWorkout = widget.onOpenWorkout;
    final onOpenSession = widget.onOpenSession;
    final discarding = widget.discarding;
    final colors = FsColors.of(context);
    final movable = view.week.where((day) => day.canMove).length;
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Your week'),
          const SizedBox(height: FsSectionSpacing.headToMeter),
          for (final day in view.week) ...<Widget>[
            FsChevronRow(
              key: ValueKey<String>('fs-week-${day.date.iso}'),
              emphasis: day.isToday
                  ? FsRowEmphasis.current
                  : FsRowEmphasis.plain,
              leading: _Weekday(date: day.date),
              // An opening row names its stored workout. Today's optional
              // off-day workout opens from the card above.
              title: _single(day)?.title ?? day.title,
              subtitle: <String>[
                if (day.isToday) 'Today',
                if (day.detail.isNotEmpty) day.detail,
                if (day.movedFrom != null)
                  'From ${weekdayName(day.movedFrom!)}',
              ].join(' · '),
              dim: day.dim,
              mark:
                  day.done ||
                      (day.planDay.isTrain && (_single(day)?.finished ?? false))
                  ? FsRowMark.check
                  : day.opens && !day.listsWorkouts
                  ? FsRowMark.chevron
                  : FsRowMark.none,
              semanticLabel: <String>[
                '${heroDateLine(day.date)}: ${_single(day)?.title ?? day.title}',
                if (day.detail.isNotEmpty) day.detail,
                if (day.movedFrom != null)
                  'Moved here from ${weekdayName(day.movedFrom!)}',
                // A day whose workouts are listed one by one says nothing of
                // the day's box here: each listed row says where it stands.
                if (day.done && !day.listsWorkouts) 'Workout complete',
              ].join('. '),
              onTap:
                  day.opens &&
                      !day.listsWorkouts &&
                      (discarding == null || _single(day)?.id != discarding)
                  ? () => day.sessions.length == 1
                        ? onOpenSession(day.date, day.sessions.single.id)
                        : onOpenWorkout(day.date)
                  : null,
              // With no other day to trade with there is nothing to pick.
              action: day.canMove && movable > 1
                  ? FsButton.mini(
                      key: ValueKey<String>('fs-move-${day.date.iso}'),
                      label: 'Move',
                      semanticLabel:
                          'Move ${weekdayName(day.date)}: ${day.title}',
                      onPressed: _resetting ? null : () => _move(view, day),
                    )
                  : null,
            ),
            // Every workout of a past or later day, each by its id (F39,
            // D12). Today's are on today's card.
            if (!day.isToday)
              for (final session in [
                if (day.listsWorkouts) ...day.sessions,
                ...day.own.where(
                  (session) => !widget.personalIds.contains(session.id),
                ),
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 52),
                  child: FsChevronRow(
                    key: ValueKey<String>('fs-week-workout-${session.id}'),
                    title: session.title,
                    subtitle:
                        'Started ${clockTime(session.startedAtWallClock)} · '
                        '${session.finished ? 'Finished · Tap to view' : 'In progress · Tap to continue'}',
                    mark: session.finished
                        ? FsRowMark.check
                        : FsRowMark.chevron,
                    onTap: session.id == discarding
                        ? null
                        : () => onOpenSession(day.date, session.id),
                  ),
                ),
          ],
          if (view.canReset) ...<Widget>[
            const SizedBox(height: 12),
            FsButton.ghost(
              key: const ValueKey<String>('fs-reset-week'),
              label: 'Reset week',
              onPressed: _resetting ? null : () => _reset(view),
            ),
          ],
          if (_failed != null) ...<Widget>[
            const SizedBox(height: 8),
            // Its own stop for a screen reader: joined to the page's, the
            // whole page would be what is said.
            Semantics(
              key: _failedLine,
              container: true,
              liveRegion: true,
              child: Text(
                _failed!,
                key: const ValueKey<String>('fs-reset-problem'),
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Earlier days" or "Later days": each day outside this week that holds a
/// workout, oldest first, and under it each of its workouts, opened by its
/// id (F39, the maintainer's decision D12).
class _OtherDaysCard extends ConsumerStatefulWidget {
  const _OtherDaysCard({
    super.key,
    this.indexMonths = false,
    required this.title,
    required this.days,
    required this.rowKey,
    required this.onOpenSession,
    required this.discarding,
    required this.personalIds,
  });

  final String title;
  final List<TrainDay> days;
  final bool indexMonths;
  final String rowKey;
  final void Function(LocalDate day, String sessionId) onOpenSession;

  /// The id of the workout being discarded, whose row opens nothing.
  final String? discarding;
  final Set<String> personalIds;

  @override
  ConsumerState<_OtherDaysCard> createState() => _OtherDaysCardState();
}

class _OtherDaysCardState extends ConsumerState<_OtherDaysCard> {
  LocalStore? _owner;
  Object? _menu;
  (int, int)? _landing;
  final _heading = GlobalKey();

  bool _active(LocalStore store) =>
      mounted &&
      identical(store, ref.read(localStoreProvider)) &&
      TickerMode.valuesOf(context).enabled &&
      ModalRoute.isCurrentOf(context) != false;

  void _choose(LocalStore store, Object menu, (int, int) month) {
    if (!_active(store) || !identical(menu, _menu)) return;
    if (!widget.days.any(
      (day) =>
          (day.date.year, day.date.month) == month &&
          day.sessions.any(
            (session) => !widget.personalIds.contains(session.id),
          ),
    )) {
      return;
    }
    setState(() {
      _menu = null;
      _landing = month;
    });
    // Collapsing the index changes the scroll extent. Use the heading's
    // actual position after layout, including at large accessibility sizes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active(store) || _landing != month || _menu != null) return;
      final target = _heading.currentContext;
      if (target == null) return;
      final focus = Focus.of(target)..requestFocus();
      Scrollable.ensureVisible(target);
      if (kIsWeb ||
          (defaultTargetPlatform != TargetPlatform.android &&
              defaultTargetPlatform != TargetPlatform.iOS)) {
        return;
      }
      // Only on an explicit jump, after the heading has reached the viewport.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_active(store) &&
            _landing == month &&
            identical(_heading.currentContext, target) &&
            focus.hasPrimaryFocus) {
          target.findRenderObject()?.sendSemanticsEvent(
            const FocusSemanticEvent(),
          );
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(localStoreProvider);
    final colors = FsColors.of(context);
    final days = widget.days
        .where(
          (day) => day.sessions.any(
            (session) => !widget.personalIds.contains(session.id),
          ),
        )
        .toList();
    if (days.isEmpty) return const SizedBox.shrink();
    final rowKey = widget.rowKey;
    final discarding = widget.discarding;
    final onOpenSession = widget.onOpenSession;
    // D12 lists all saved days, oldest first. Index only months with rows.
    final starts = <(int, int), LocalDate>{};
    if (widget.indexMonths) {
      for (final day in days) {
        final date = day.date;
        starts.putIfAbsent((date.year, date.month), () => date);
      }
    }
    if (!identical(store, _owner) || !_active(store) || starts.length < 2) {
      _owner = store;
      _menu = null;
      _landing = null;
    }
    final menu = _menu;
    return Padding(
      padding: const EdgeInsets.only(top: FsSpacing.block),
      child: FsCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FsSectionHead(title: widget.title),
            if (starts.length > 1) ...[
              const SizedBox(height: FsSpacing.block),
              FsButton.ghost(
                key: const ValueKey('fs-history-months'),
                label: menu == null ? 'Go to month' : 'Cancel',
                onPressed: () {
                  if (!_active(store) || !identical(menu, _menu)) return;
                  setState(() {
                    _landing = null;
                    _menu = menu == null ? Object() : null;
                  });
                },
              ),
              if (menu != null) ...[
                const SizedBox(height: FsSpacing.heroGap),
                Wrap(
                  spacing: FsSpacing.heroGap,
                  runSpacing: FsSpacing.heroGap,
                  children: [
                    for (final date in starts.values.toList().reversed)
                      FsButton.mini(
                        key: ValueKey((date.year, date.month)),
                        label: monthAndYear(date),
                        onPressed: () =>
                            _choose(store, menu, (date.year, date.month)),
                      ),
                  ],
                ),
              ],
            ],
            for (final day in days) ...<Widget>[
              const SizedBox(height: 12),
              Focus(
                skipTraversal: true,
                child: Semantics(
                  header: true,
                  key: day.date == starts[_landing] ? _heading : null,
                  child: Text(
                    widget.indexMonths
                        ? '${heroDateLine(day.date)}, ${day.date.year}'
                        : heroDateLine(day.date),
                    style: FsText.bodySmall.copyWith(color: colors.textMuted),
                  ),
                ),
              ),
              for (final session in day.sessions.where(
                (session) => !widget.personalIds.contains(session.id),
              )) ...<Widget>[
                const SizedBox(height: 8),
                FsChevronRow(
                  key: ValueKey<String>('$rowKey-${session.id}'),
                  title: session.title,
                  subtitle:
                      'Started ${clockTime(session.startedAtWallClock)} · '
                      '${session.finished ? 'Finished · Tap to view' : 'In progress · Tap to continue'}',
                  mark: session.finished ? FsRowMark.check : FsRowMark.chevron,
                  onTap: session.id == discarding
                      ? null
                      : () => onOpenSession(day.date, session.id),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// The one stored workout of [day] when its row opens it, or null.
WorkoutSummary? _single(TrainDay day) =>
    day.opens && day.sessions.length == 1 && !day.listsWorkouts
    ? day.sessions.single
    : null;

/// "THU" over "12" at the left of a week row.
class _Weekday extends StatelessWidget {
  const _Weekday({required this.date});

  final LocalDate date;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return SizedBox(
      width: 52,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            shortWeekdayName(date).toUpperCase(),
            style: FsWorkoutText.weekday.copyWith(color: colors.textMuted),
          ),
          Text(
            '${date.day}',
            style: FsWorkoutText.weekdayNumber.copyWith(color: colors.text),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return FsCard(
      child: Text(
        'Loading your plan…',
        style: FsText.body.copyWith(color: FsColors.of(context).textMuted),
      ),
    );
  }
}

class _LoadFailedCard extends StatelessWidget {
  const _LoadFailedCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Your plan could not be loaded.',
            style: FsText.body.copyWith(color: colors.text),
          ),
          const SizedBox(height: 14),
          FsButton.ghost(label: 'Try again', onPressed: onRetry),
        ],
      ),
    );
  }
}
