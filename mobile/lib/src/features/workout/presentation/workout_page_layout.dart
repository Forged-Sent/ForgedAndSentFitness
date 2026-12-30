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
