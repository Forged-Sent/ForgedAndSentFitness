import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../domain/workout_session.dart';
import 'move_day_dialog.dart';
import 'train_view_model.dart';
import 'workout_view_model.dart' show sessionForDayProvider, weekChangedNotice;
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
/// challenge buttons, calendar strip, charts and plan form belong to later
/// build steps and are not here.
class TrainPage extends ConsumerWidget {
  const TrainPage({
    super.key,
    required this.onOpenWorkout,
    required this.onFinishWorkout,
  });

  /// Opens the workout page of one day.
  final ValueChanged<LocalDate> onOpenWorkout;

  /// Opens the workout page of the request's day and taps its Finish for
  /// him: "Finish now" on the "Workout in progress" card. The page then
  /// finishes it, or asks first, exactly as its own Finish button does.
  final ValueChanged<FinishNowRequest> onFinishWorkout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trainViewModelProvider);
    // While a new value is on its way the last one stays on screen.
    final view = state.value;
    final destination = ShellDestinations.train;
    // A discard that did not happen is said on the workout's card. It is
    // said here if that card is not there: the workout was finished first, or
    // the phone's date went back to its day or before it. It is said for as
    // long as the workout is still there and not finished.
    final problem = ref.watch(discardProblemProvider);
    final named = problem == null
        ? null
        : ref.watch(sessionForDayProvider(problem.day)).value;
    final problemHere =
        problem != null &&
        problem.sessionId != view?.carriedOver?.id &&
        (problem.result == DiscardResult.finished ||
            (named != null &&
                named.id == problem.sessionId &&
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
          child: view == null
              ? state.hasError
                    ? _LoadFailedCard(
                        onRetry: () =>
                            ref.read(trainViewModelProvider.notifier).retry(),
                      )
                    : const _LoadingCard()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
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
                    if (view.carriedOver != null) ...<Widget>[
                      _CarriedOverCard(
                        session: view.carriedOver!,
                        seen: view.carriedOverSeen,
                        onOpen: () => onOpenWorkout(view.carriedOver!.day),
                        onFinishNow: onFinishWorkout,
                      ),
                      const SizedBox(height: FsSpacing.block),
                    ],
                    _TodayCard(
                      view: view,
                      onOpen: () => onOpenWorkout(view.today.date),
                      discarding: ref.watch(workoutBeingDiscardedProvider),
                    ),
                    const SizedBox(height: FsSpacing.block),
                    _WeekCard(
                      view: view,
                      onOpenWorkout: onOpenWorkout,
                      discarding: ref.watch(workoutBeingDiscardedProvider),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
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
    required this.session,
    required this.seen,
    required this.onOpen,
    required this.onFinishNow,
  });

  final WorkoutSession session;

  /// The week the card is drawn from: a discard is made on it.
  final WeekSeen? seen;
  final VoidCallback onOpen;
  final ValueChanged<FinishNowRequest> onFinishNow;

  @override
  ConsumerState<_CarriedOverCard> createState() => _CarriedOverCardState();
}

class _CarriedOverCardState extends ConsumerState<_CarriedOverCard> {
  /// "Finish now": a request for this workout, at the moment of the tap.
  void _finishNow() => widget.onFinishNow(
    FinishNowRequest.issue(
      day: widget.session.day,
      sessionId: widget.session.id,
      tappedAt: ref.read(clockProvider).now(),
    ),
  );

  Future<void> _discard() async {
    if (ref.read(workoutBeingDiscardedProvider) != null) return;
    final session = widget.session;
    final seen = widget.seen;
    // Train's own, taken before the question: the workout can be finished
    // while it is open, and this card is then gone.
    final train = ref.read(trainViewModelProvider.notifier);
    final sure = await showFsDialog<bool>(
      context,
      builder: (BuildContext context) => _DiscardDialog(session: session),
    );
    // Android back, and "Keep it", answer no.
    if (sure != true) return;
    // Once it is stored the card goes when Train is drawn again from the
    // store, or shows the next workout left open, if there is one.
    await train.discard(session, seen);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final session = widget.session;
    final problem = ref.watch(discardProblemProvider);
    final failed = problem?.sessionId == session.id;
    // From his "Discard" in the question until the store answers, neither
    // button takes a tap, nor the row.
    final discarding = ref.watch(workoutBeingDiscardedProvider) != null;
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
              onPressed: discarding ? null : _finishNow,
            ),
            second: FsButton.ghost(
              key: const ValueKey<String>('fs-train-discard'),
              label: 'Discard',
              semanticLabel: 'Discard this workout',
              onPressed: discarding ? null : _discard,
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
class _DiscardDialog extends StatelessWidget {
  const _DiscardDialog({required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final body = FsText.body.copyWith(color: colors.text);
    return FsDialog(
      tone: FsDialogTone.warning,
      title: 'Discard this workout?',
      actions: <Widget>[
        FsButton(
          key: const ValueKey<String>('fs-discard-confirm'),
          label: 'Discard',
          onPressed: () => Navigator.of(context).pop(true),
        ),
        FsButton.ghost(
          key: const ValueKey<String>('fs-discard-keep'),
          label: 'Keep it',
          onPressed: () => Navigator.of(context).pop(false),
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

/// Today: the date, where the day stands, and the session to open. The
/// prototype's `.day-panel`.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.view,
    required this.onOpen,
    required this.discarding,
  });

  final TrainView view;
  final VoidCallback onOpen;

  /// The day of the workout being discarded, or null. If the phone's date
  /// has gone back to it, today's row would open that workout: it does not.
  final LocalDate? discarding;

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
    final detail = '${today.detail} · $state';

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
          if (today.opens)
            FsChevronRow(
              key: const ValueKey<String>('fs-train-today'),
              title: today.title,
              subtitle: detail,
              mark: today.done ? FsRowMark.check : FsRowMark.chevron,
              onTap: today.date == discarding ? null : onOpen,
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
          ] else if (today.optionalOff) ...<Widget>[
            const SizedBox(height: 12),
            FsChevronRow(
              key: const ValueKey<String>('fs-train-today'),
              title: session!.title,
              // The session's own kind and length: the plan's line for
              // the day says only that the day is off.
              subtitle:
                  '${session.sessionType} · ${session.minutes} min · $state',
              mark: FsRowMark.chevron,
              onTap: today.date == discarding ? null : onOpen,
            ),
          ],
        ],
      ),
    );
  }
}

/// "Your week": one row per day, Monday to Sunday. The prototype's
/// `drawWeek`, with "Move" on each day he can trade and "Reset week" while
/// there is a trade to put back.
class _WeekCard extends ConsumerStatefulWidget {
  const _WeekCard({
    required this.view,
    required this.onOpenWorkout,
    required this.discarding,
  });

  final TrainView view;
  final ValueChanged<LocalDate> onOpenWorkout;

  /// The day of a workout being discarded: its row opens nothing until the
  /// store answers.
  final LocalDate? discarding;

  @override
  ConsumerState<_WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends ConsumerState<_WeekCard> {
  bool _resetting = false;
  String? _failed;
  final GlobalKey _failedLine = GlobalKey();

  /// [view] is the week the button he taps was drawn with.
  Future<void> _reset(TrainView view) async {
    setState(() {
      _resetting = true;
      _failed = null;
    });
    final result = await ref
        .read(trainViewModelProvider.notifier)
        .resetWeek(view.seen, view.week.first.date);
    if (!mounted) return;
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
    setState(() => _failed = null);
    final changed = await showMoveDayDialog(context, day.date, view);
    if (!mounted || !changed) return;
    setState(() => _failed = weekChangedNotice);
    bringIntoView(_failedLine);
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final onOpenWorkout = widget.onOpenWorkout;
    final colors = FsColors.of(context);
    final movable = view.week.where((day) => day.canMove).length;
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Your week'),
          const SizedBox(height: FsSectionSpacing.headToMeter),
          for (final day in view.week)
            FsChevronRow(
              key: ValueKey<String>('fs-week-${day.date.iso}'),
              emphasis: day.isToday
                  ? FsRowEmphasis.current
                  : FsRowEmphasis.plain,
              leading: _Weekday(date: day.date),
              title: day.title,
              subtitle: <String>[
                if (day.isToday) 'Today',
                if (day.detail.isNotEmpty) day.detail,
                if (day.movedFrom != null)
                  'From ${weekdayName(day.movedFrom!)}',
              ].join(' · '),
              dim: day.dim,
              mark: day.done
                  ? FsRowMark.check
                  : day.opens
                  ? FsRowMark.chevron
                  : FsRowMark.none,
              semanticLabel: <String>[
                '${heroDateLine(day.date)}: ${day.title}',
                if (day.detail.isNotEmpty) day.detail,
                if (day.movedFrom != null)
                  'Moved here from ${weekdayName(day.movedFrom!)}',
                if (day.done) 'Workout complete',
              ].join('. '),
              onTap: day.opens && day.date != widget.discarding
                  ? () => onOpenWorkout(day.date)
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
