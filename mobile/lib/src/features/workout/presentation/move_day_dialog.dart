import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_chevron_row.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../domain/week_order.dart';
import '../domain/workout_session.dart';
import 'train_view_model.dart';

/// "Move": he picks the day of this week that [day] trades sessions with.
/// The prototype's `openMoveDay`.
Future<void> showMoveDayDialog(BuildContext context, LocalDate day) =>
    showFsDialog<void>(context, builder: (context) => _MoveDayDialog(day: day));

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
  const _MoveDayDialog({required this.day});

  final LocalDate day;

  @override
  ConsumerState<_MoveDayDialog> createState() => _MoveDayDialogState();
}

class _MoveDayDialogState extends ConsumerState<_MoveDayDialog> {
  bool _busy = false;
  String? _problem;
  final GlobalKey _problemLine = GlobalKey();

  /// [seen] is the week the row he taps was drawn from.
  Future<void> _trade(WeekSeen seen, LocalDate other) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final result = await ref
        .read(trainViewModelProvider.notifier)
        .trade(seen, widget.day, other);
    if (!mounted) return;
    if (result == WeekChange.stored) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _problem = switch (result) {
        WeekChange.refused => 'One of these days can no longer be moved.',
        WeekChange.changed => weekChangedNotice,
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
    final view = ref.watch(trainViewModelProvider).value;
    final week = view?.week;
    final others = <TrainDay>[
      for (final day in week ?? const <TrainDay>[])
        if (day.date != widget.day) day,
    ];
    // The day may have turned while the box is open.
    final source = <TrainDay>[
      for (final day in week ?? const <TrainDay>[])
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
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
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
              onTap: open(day) && !_busy
                  ? () => _trade(view!.seen, day.date)
                  : null,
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
