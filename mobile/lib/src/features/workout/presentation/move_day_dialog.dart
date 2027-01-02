import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_chevron_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../domain/week_order.dart';
import 'train_view_model.dart';

/// "Move": he picks the day of this week that [day] trades sessions with.
/// The prototype's `openMoveDay`.
///
/// [view] is the week he tapped "Move" in, and the trade is made on it. True
/// if the week had changed by the time he picked: nothing was traded, and
/// Train says so, because he has to look at both days again.
Future<bool> showMoveDayDialog(
  BuildContext context,
  LocalDate day,
  TrainView view,
) async =>
    await showFsDialog<bool>(
      context,
      builder: (context) => TrainStoreDialog(
        store: view.store,
        child: _MoveDayDialog(day: day, view: view),
      ),
    ) ??
    false;

/// Removes private dialog content as soon as its store stops being active,
/// including while the route is fading out.
class TrainStoreDialog extends ConsumerWidget {
  const TrainStoreDialog({super.key, required this.store, required this.child});

  final LocalStore store;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (identical(ref.watch(localStoreProvider), store)) return child;
    final route = ModalRoute.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted &&
          !identical(ref.read(localStoreProvider), store) &&
          route != null &&
          route.isActive) {
        // Another dialog may be above ours. Remove only this stale route.
        route.navigator?.removeRoute(route);
      }
    });
    return const SizedBox.shrink();
  }
}

/// Scrolls the line [key] names into view once it is laid out. What went
/// wrong is said below the days, and at a large text size that is below
/// the screen.
void bringIntoView(GlobalKey key) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final line = key.currentContext;
    if (line != null) {
      Scrollable.ensureVisible(
        line,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  });
}

class _MoveDayDialog extends ConsumerStatefulWidget {
  const _MoveDayDialog({required this.day, required this.view});

  final LocalDate day;
  final TrainView view;

  @override
  ConsumerState<_MoveDayDialog> createState() => _MoveDayDialogState();
}

class _MoveDayDialogState extends ConsumerState<_MoveDayDialog> {
  bool _busy = false;
  String? _problem;
  final GlobalKey _problemLine = GlobalKey();

  bool get _active =>
      mounted && identical(widget.view.store, ref.read(localStoreProvider));

  Future<void> _trade(LocalDate other) async {
    if (!_active || _busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final result = await ref
        .read(trainViewModelProvider.notifier)
        .trade(widget.view.store, widget.view.seen, widget.day, other);
    if (!_active || ModalRoute.isCurrentOf(context) != true) return;
    if (result == WeekChange.stored || result == WeekChange.changed) {
      Navigator.of(context).pop(result == WeekChange.changed);
      return;
    }
    setState(() {
      _busy = false;
      _problem = switch (result) {
        WeekChange.refused => 'One of these days can no longer be moved.',
        _ => 'That did not save. Try again.',
      };
    });
    bringIntoView(_problemLine);
  }

  static String _reason(MoveBar bar) => switch (bar) {
    MoveBar.restDay => 'Your weekly rest day',
    MoveBar.past => 'Already past',
    MoveBar.started => 'Already started',
    MoveBar.noPlan => 'Not in your plan',
  };

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final weekday = weekdayName(widget.day);
    // The week he tapped "Move" in. Drawn again only while it is that week
    // still, as when a day turns while the box is open.
    final now = ref.watch(trainViewModelProvider).value;
    final week =
        (now != null &&
                    identical(now.store, widget.view.store) &&
                    now.seen == widget.view.seen
                ? now
                : widget.view)
            .week;
    final others = <TrainDay>[
      for (final day in week)
        if (day.date != widget.day) day,
    ];
    // The day may have turned while the box is open.
    final source = <TrainDay>[
      for (final day in week)
        if (day.date == widget.day) day,
    ].firstOrNull;
    bool open(TrainDay day) => (source?.canMove ?? false) && day.canMove;

    return PopScope(
      // While a trade is being stored the box stays, to say what came of it.
      canPop: !_busy,
      child: FsDialog(
        title: 'Move $weekday',
        actions: <Widget>[
          FsButton.ghost(
            key: const ValueKey<String>('fs-move-cancel'),
            label: 'Cancel',
            onPressed: _busy
                ? null
                : () {
                    if (_active && ModalRoute.isCurrentOf(context) == true) {
                      Navigator.of(context).pop();
                    }
                  },
          ),
        ],
        children: <Widget>[
          Text(
            'Pick the day to trade with. The two days change places for this '
            'week only. Your plan stays as it is.',
            style: FsWorkoutText.dialogBody.copyWith(color: colors.text),
          ),
          const SizedBox(height: 8),
          if (!others.any(open))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'No other day this week can take it.',
                style: FsText.body.copyWith(color: colors.text),
              ),
            ),
          for (final day in others)
            FsChevronRow(
              key: ValueKey<String>('fs-move-to-${day.date.iso}'),
              emphasis: FsRowEmphasis.plain,
              title: '${weekdayName(day.date)}: ${day.title}',
              subtitle: day.canMove ? day.detail : _reason(day.moveBar!),
              mark: FsRowMark.none,
              dim: !open(day) || day.dim,
              semanticLabel: open(day)
                  ? <String>[
                      'Trade with ${weekdayName(day.date)}: ${day.title}',
                      if (day.detail.isNotEmpty) day.detail,
                    ].join('. ')
                  : day.canMove
                  ? '${weekdayName(day.date)}: ${day.title}'
                  : '${weekdayName(day.date)}: ${day.title}. '
                        '${_reason(day.moveBar!)}',
              onTap: open(day) && !_busy ? () => _trade(day.date) : null,
            ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                key: _problemLine,
                // Its own stop for a screen reader, as on Train.
                container: true,
                liveRegion: true,
                child: Text(
                  _problem!,
                  key: const ValueKey<String>('fs-move-problem'),
                  style: FsText.bodySmall.copyWith(color: colors.danger),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
