part of 'workout_page.dart';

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

/// A single UI tick for the session clock, rest bars and picker. The
/// timestamps stay in the session. A changed phone clock can move a rest
/// back across zero even while nothing in the store has changed.
final _workoutTime = NotifierProvider.autoDispose<_WorkoutTime, DateTime>(
  _WorkoutTime.new,
);

class _WorkoutTime extends Notifier<DateTime> {
  @override
  DateTime build() {
    final clock = ref.watch(clockProvider);
    final timer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = clock.now();
    });
    ref.onDispose(timer.cancel);
    return clock.now();
  }
}

class _EverySecond extends ConsumerWidget {
  const _EverySecond({
    required this.running,
    required this.builder,
    this.until,
  });

  final bool running;
  final DateTime? until;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (running) {
      final end = until;
      // Keep the final GO stable. If the clock moves back before the
      // deadline, the selection changes and this view ticks again.
      ref.watch(
        _workoutTime.select(
          (now) => end != null && !now.isBefore(end) ? end : now,
        ),
      );
    }
    // A newly opened picker can be built between two ticks.
    return builder(context, ref.watch(clockProvider).now());
  }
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
