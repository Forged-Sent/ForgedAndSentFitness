import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell_destinations.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../core/time_text.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_chevron_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../domain/workout_session.dart';
import 'train_view_model.dart';

/// Train: today's session and this week, Monday to Sunday.
///
/// The prototype's `drawTrain`, `drawDayWorkout` and `drawWeek`. Its
/// challenge buttons, calendar strip, charts and plan form belong to later
/// build steps and are not here.
class TrainPage extends ConsumerWidget {
  const TrainPage({
    super.key,
    required this.onOpenWorkout,
    required this.onOpenSession,
  });

  /// Opens the workout page of one day.
  final ValueChanged<LocalDate> onOpenWorkout;

  /// Opens one workout of a day by its id, when Train lists that day's
  /// workouts one by one ([TrainDay.listsWorkouts]).
  final void Function(LocalDate day, String sessionId) onOpenSession;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trainViewModelProvider);
    // While a new value is on its way the last one stays on screen.
    final view = state.value;
    final destination = ShellDestinations.train;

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
                    if (view.carriedOver != null) ...<Widget>[
                      _CarriedOverCard(
                        view: view,
                        // By its id, so it is this workout that opens.
                        onOpen: () => onOpenSession(
                          view.carriedOver!.day,
                          view.carriedOver!.id,
                        ),
                      ),
                      const SizedBox(height: FsSpacing.block),
                    ],
                    _TodayCard(
                      view: view,
                      // A day that holds one workout opens it by its id, so
                      // another arriving later is never the one opened.
                      onOpen: () => view.todaySessions.length == 1
                          ? onOpenSession(
                              view.today.date,
                              view.todaySessions.single.id,
                            )
                          : onOpenWorkout(view.today.date),
                      onOpenSession: (String id) =>
                          onOpenSession(view.today.date, id),
                    ),
                    const SizedBox(height: FsSpacing.block),
                    _WeekCard(
                      view: view,
                      onOpenWorkout: onOpenWorkout,
                      onOpenSession: onOpenSession,
                    ),
                    if (view.earlier.isNotEmpty) ...<Widget>[
                      const SizedBox(height: FsSpacing.block),
                      _OtherDaysCard(
                        key: const ValueKey<String>('fs-train-earlier'),
                        title: 'Earlier days',
                        days: view.earlier,
                        rowKey: 'fs-earlier-workout',
                        onOpenSession: onOpenSession,
                      ),
                    ],
                    if (view.later.isNotEmpty) ...<Widget>[
                      const SizedBox(height: FsSpacing.block),
                      _OtherDaysCard(
                        key: const ValueKey<String>('fs-train-later'),
                        title: 'Later days',
                        days: view.later,
                        rowKey: 'fs-later-workout',
                        onOpenSession: onOpenSession,
                      ),
                    ],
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
class _CarriedOverCard extends StatelessWidget {
  const _CarriedOverCard({required this.view, required this.onOpen});

  final TrainView view;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final session = view.carriedOver!;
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
            onTap: onOpen,
          ),
        ],
      ),
    );
  }
}

/// Today: the date, where the day stands, and the session to open. The
/// prototype's `.day-panel`.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.view,
    required this.onOpen,
    required this.onOpenSession,
  });

  final TrainView view;
  final VoidCallback onOpen;
  final ValueChanged<String> onOpenSession;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final today = view.today;
    final session = view.todaySession;

    final String detail;
    if (session != null && session.finished) {
      detail = '${today.detail} · Finished · Tap to view';
    } else if (session != null) {
      detail = '${today.detail} · In progress · Tap to continue';
    } else {
      detail = '${today.detail} · Tap to open';
    }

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
                onTap: () => onOpenSession(session.id),
              ),
            ],
          ] else if (today.opens)
            FsChevronRow(
              key: const ValueKey<String>('fs-train-today'),
              title: today.title,
              subtitle: detail,
              mark: today.done ? FsRowMark.check : FsRowMark.chevron,
              onTap: onOpen,
            )
          else
            Text(
              view.message ?? '',
              key: const ValueKey<String>('fs-train-message'),
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
        ],
      ),
    );
  }
}

/// "Your week": one row per day, Monday to Sunday. The prototype's
/// `drawWeek`.
class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.view,
    required this.onOpenWorkout,
    required this.onOpenSession,
  });

  final TrainView view;
  final ValueChanged<LocalDate> onOpenWorkout;
  final void Function(LocalDate day, String sessionId) onOpenSession;

  @override
  Widget build(BuildContext context) {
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
              // A day that holds one stored workout names that workout, not
              // what the plan holds for the day, and is marked finished
              // when it is, whatever the day's box says.
              title: _single(day)?.title ?? day.title,
              subtitle: <String>[
                if (day.isToday) 'Today',
                if (day.detail.isNotEmpty) day.detail,
              ].join(' · '),
              dim: day.dim,
              mark: day.done || (_single(day)?.finished ?? false)
                  ? FsRowMark.check
                  : day.opens && !day.listsWorkouts
                  ? FsRowMark.chevron
                  : FsRowMark.none,
              semanticLabel: <String>[
                '${heroDateLine(day.date)}: ${_single(day)?.title ?? day.title}',
                if (day.detail.isNotEmpty) day.detail,
                // A day whose workouts are listed one by one says nothing of
                // the day's box here: each listed row says where it stands.
                if (day.done && !day.listsWorkouts) 'Workout complete',
              ].join('. '),
              onTap: day.opens && !day.listsWorkouts
                  ? () => day.sessions.length == 1
                        ? onOpenSession(day.date, day.sessions.single.id)
                        : onOpenWorkout(day.date)
                  : null,
            ),
            // Every workout of a past or later day, each by its id (F39,
            // D12). Today's are on today's card.
            if (day.listsWorkouts && !day.isToday)
              for (final session in day.sessions)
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
                    onTap: () => onOpenSession(day.date, session.id),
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
class _OtherDaysCard extends StatelessWidget {
  const _OtherDaysCard({
    super.key,
    required this.title,
    required this.days,
    required this.rowKey,
    required this.onOpenSession,
  });

  final String title;
  final List<TrainDay> days;
  final String rowKey;
  final void Function(LocalDate day, String sessionId) onOpenSession;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FsSectionHead(title: title),
          for (final day in days) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              heroDateLine(day.date),
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
            for (final session in day.sessions) ...<Widget>[
              const SizedBox(height: 8),
              FsChevronRow(
                key: ValueKey<String>('$rowKey-${session.id}'),
                title: session.title,
                subtitle:
                    'Started ${clockTime(session.startedAtWallClock)} · '
                    '${session.finished ? 'Finished · Tap to view' : 'In progress · Tap to continue'}',
                mark: session.finished ? FsRowMark.check : FsRowMark.chevron,
                onTap: () => onOpenSession(day.date, session.id),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// The one stored workout of [day] when its row opens it, or null.
WorkoutSummary? _single(TrainDay day) =>
    day.sessions.length == 1 && !day.listsWorkouts ? day.sessions.single : null;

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
