import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/date_text.dart';
import '../../../core/time_text.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_number_field.dart';
import '../../../design/fs_typography.dart';
import '../application/workout_card.dart';
import '../domain/prescription.dart';

/// The image and the screen reader use precisely the same approved lines.
/// The canvas has no access to the workout, its notes or the app shell.
class WorkoutCardImage extends StatefulWidget {
  const WorkoutCardImage({super.key, required WorkoutCard card}) : card = card;

  /// Keep only page and transform while the same store rereads its card.
  const WorkoutCardImage.loading({super.key}) : card = null;
  final WorkoutCard? card;

  @override
  State<WorkoutCardImage> createState() => _WorkoutCardImageState();
}

String _set(WorkoutCardSet set) {
  final amount = switch (set.measure) {
    SetMeasure.tick => 'Done',
    SetMeasure.seconds => '${set.amount} sec',
    SetMeasure.reps => '${set.amount} ${set.amount == 1 ? 'rep' : 'reps'}',
  };
  final load = set.weightLb;
  final weight = load == null
      ? ''
      : ' ${set.addedWeight ? '+' : '× '}${FsNumberField.format(load)} lb';
  return '${set.isWarmUp ? 'Warm-up · ' : ''}$amount$weight';
}

typedef _Line = ({String text, TextStyle style, double top});
const _width = 360.0;
const _inset = 20.0;
const _textWidth = _width - 2 * _inset;

TextPainter _layout(String s, TextStyle style) => TextPainter(
  text: TextSpan(text: s, style: style),
  textDirection: TextDirection.ltr,
)..layout(maxWidth: _textWidth);

/// Keep a lift with its first set. Long sets of rows continue on the next
/// page with their lift name repeated. Nothing is ellipsized.
class _Page {
  final lines = <_Line>[];

  /// Positions in the card of the lifts whose first set is on this page.
  final starts = <int>[];
  double y = _inset;
  bool hasSets = false;
  double get height => (y + _inset).clamp(360.0, double.infinity);

  double heightOf(String text, TextStyle style) {
    final painter = _layout(text, style);
    try {
      return painter.height;
    } finally {
      painter.dispose();
    }
  }

  void add(String text, TextStyle style) {
    lines.add((text: text, style: style, top: y));
    y += heightOf(text, style);
  }

  bool sameLayoutAs(_Page other) =>
      height == other.height &&
      listEquals(starts, other.starts) &&
      lines.length == other.lines.length &&
      lines.indexed.every((item) {
        final (index, line) = item;
        final previous = other.lines[index];
        return line.text == previous.text &&
            line.top == previous.top &&
            line.style.compareTo(previous.style) != RenderComparison.layout;
      });
}

List<_Page> _pages(WorkoutCard card, FsColors colors) {
  final pages = <_Page>[];
  final title = FsText.heroTitle.copyWith(
    fontSize: 27,
    height: 1.1,
    color: colors.text,
  );
  final label = FsText.heroSubtitle.copyWith(color: colors.highlight);
  final body = FsText.body.copyWith(color: colors.text);
  _Page start() {
    final page = _Page();
    pages.add(page);
    page.add('${shortDate(card.day)}, ${card.day.year}', label);
    if (card.title case final name?) {
      page.y += 5;
      page.add(name.toUpperCase(), title);
    }
    page.y += 10;
    page.add(
      '${elapsedText(card.duration)} elapsed     ·     ${card.volumeLb} lb moved',
      FsText.sectionTitle.copyWith(color: colors.text),
    );
    return page;
  }

  var page = start();
  for (final (i, lift) in card.exercises.indexed) {
    var started = false;
    final name = [
      lift.name,
      if (lift.weightPr) 'Weight PR',
      if (lift.volumePr) 'Volume PR',
    ].join('  ·  ');
    var heading = true;
    for (final set in lift.sets) {
      final text = _set(set);
      final needed =
          (heading ? 14 + page.heightOf(name, label) : 0) +
          page.heightOf(text, body);
      if (page.hasSets && page.y + needed > 440) {
        page = start();
        heading = true;
      }
      if (heading) {
        page.y += 14;
        page.add(name, label);
        heading = false;
        if (!started) {
          page.starts.add(i);
          started = true;
        }
      }
      page.add(text, body);
      page.hasSets = true;
    }
  }
  return pages;
}

class _CardPainter extends CustomPainter {
  const _CardPainter(this.page, this.colors);
  final _Page page;
  final FsColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.surface);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 4),
      Paint()..color = colors.accent,
    );
    for (final line in page.lines) {
      final painter = _layout(line.text, line.style);
      try {
        painter.paint(canvas, Offset(_inset, line.top));
      } finally {
        painter.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.page != page || colors != old.colors;
}

/// InteractiveViewer includes the empty margins around the fitted card.
/// Bound every transform, including each tick of a fling, to the paint.
class _CardController extends TransformationController {
  _CardController(this.viewport, this.fitted);

  final Size viewport;
  final Size fitted;
  bool _acceptGesture = false;

  void beginGesture(ScaleStartDetails _) => _acceptGesture = true;

  void endGesture(ScaleEndDetails details) {
    // Wheel and trackpad signals finish synchronously, with no velocity.
    // InteractiveViewer may still tick an older fling after that signal.
    if (details.velocity.pixelsPerSecond == Offset.zero &&
        details.scaleVelocity == 0) {
      _acceptGesture = false;
    }
  }

  @override
  set value(Matrix4 next) {
    if (_acceptGesture) super.value = _bounded(next);
  }

  Matrix4 _bounded(Matrix4 next) {
    final scale = next.getMaxScaleOnAxis();
    double bound(double view, double extent, double translation) {
      final center = view * (1 - scale) / 2;
      final room = (extent * scale - view).clamp(0.0, double.infinity) / 2;
      return translation.clamp(center - room, center + room);
    }

    final dx = next.entry(0, 3);
    final dy = next.entry(1, 3);
    final x = bound(viewport.width, fitted.width, dx);
    final y = bound(viewport.height, fitted.height, dy);
    return x == dx && y == dy
        ? next
        : (next.clone()
            ..setEntry(0, 3, x)
            ..setEntry(1, 3, y));
  }

  void move(double scale, [Offset shift = Offset.zero]) {
    // A key, slider or page change supersedes any outstanding fling.
    _acceptGesture = false;
    final translation = viewport.center(Offset.zero) * (1 - scale) + shift;
    super.value = _bounded(
      Matrix4.identity()
        ..setEntry(0, 0, scale)
        ..setEntry(1, 1, scale)
        ..setEntry(0, 3, translation.dx)
        ..setEntry(1, 3, translation.dy),
    );
  }
}

class _WorkoutCardImageState extends State<WorkoutCardImage> {
  final _zoom = ValueNotifier(1.0);
  late _CardController _tc = _CardController(Size.zero, Size.zero)
    ..addListener(_syncZoom);
  late List<_Page> _pagesOfCard;
  int _index = 0;
  bool _picking = false;
  int _generation = 0;
  final _focus = FocusNode();
  final _firstLift = FocusNode();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final card = widget.card;
    _pagesOfCard = card == null ? const [] : _pages(card, FsColors.of(context));
  }

  @override
  void didUpdateWidget(WorkoutCardImage old) {
    super.didUpdateWidget(old);
    final card = widget.card;
    if (card == null) {
      _pagesOfCard = const [];
      _picking = false;
      if (old.card != null) _generation++;
      return;
    }
    if (old.card != card) {
      final next = _pages(card, FsColors.of(context));
      // A held read removed all of the previous content. Keep the position
      // if this page still exists in the same owner's finished workout.
      if (old.card == null && _index < next.length) {
        _pagesOfCard = next;
        return;
      }
      final same =
          next.length == _pagesOfCard.length &&
          next.indexed.every((p) => p.$2.sameLayoutAs(_pagesOfCard[p.$1]));
      _pagesOfCard = next;
      if (!same) {
        _generation++;
        _index = 0;
        _picking = false;
        _tc.move(1);
      }
    }
  }

  @override
  void dispose() {
    _tc.dispose();
    _zoom.dispose();
    _focus.dispose();
    _firstLift.dispose();
    super.dispose();
  }

  bool _canUse(int generation) =>
      mounted &&
      widget.card != null &&
      generation == _generation &&
      TickerMode.valuesOf(context).enabled &&
      ModalRoute.isCurrentOf(context) != false;

  void _go(int delta, int generation) {
    if (!_canUse(generation) || _picking) return;
    final next = _index + delta;
    if (next < 0 || next >= _pagesOfCard.length) return;
    _tc.move(1);
    setState(() => _index = next);
  }

  void _openPicker(int generation) {
    if (!_canUse(generation) || _picking || _pagesOfCard.length < 2) return;
    final pickerGeneration = ++_generation;
    setState(() => _picking = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_canUse(pickerGeneration) && _picking) {
        _firstLift.requestFocus();
      }
    });
  }

  void _closePicker(int generation, {int? page}) {
    if (!_canUse(generation) || !_picking) return;
    if (page != null) _tc.move(1);
    setState(() {
      _picking = false;
      if (page != null) _index = page;
    });
    _focus.requestFocus();
  }

  /// Only the approved names of the current card. The ordinal tells
  /// repeated lifts apart.
  Widget _liftPicker(WorkoutCard card, FsColors colors) {
    final generation = _generation;
    final style = TextButton.styleFrom(foregroundColor: colors.text);
    Widget choice(String label, {int? page, FocusNode? focusNode}) => Builder(
      builder: (context) => TextButton(
        focusNode: focusNode,
        style: style,
        onPressed: () => _closePicker(generation, page: page),
        onFocusChange: (focused) {
          // Tab can wrap in either direction through the fixed Close button.
          if (focused &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional) {
            Scrollable.ensureVisible(context, alignment: 0.5);
          }
        },
        child: Text(label),
      ),
    );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Jump to lift',
              style: FsText.sectionTitle.copyWith(color: colors.text),
            ),
          ),
          for (final (start, page) in _pagesOfCard.indexed)
            for (final i in page.starts)
              choice(
                '${i + 1}. ${card.exercises[i].name} · Page ${start + 1}',
                focusNode: i == 0 ? _firstLift : null,
                page: start,
              ),
          choice('Back to card'),
        ],
      ),
    );
  }

  void _syncZoom() =>
      _zoom.value = _tc.value.getMaxScaleOnAxis().clamp(1.0, 4.0);

  void _resize(Size viewport, Size card) {
    if (viewport.isEmpty) return;
    final fitted = applyBoxFit(BoxFit.contain, card, viewport).destination;
    if (_tc.viewport == viewport && _tc.fitted == fitted) return;

    // Preserve the point on the painted image, not on its outer margins.
    // Give the resized viewer its own transform before its first paint. The
    // previous viewer may still have a running fling until it is unmounted.
    final previous = _tc..removeListener(_syncZoom);
    _tc = _CardController(viewport, fitted);
    if (!previous.fitted.isEmpty && !previous.value.isIdentity()) {
      final oldCenter = previous.viewport.center(Offset.zero);
      final shift = (oldCenter - previous.toScene(oldCenter)).scale(
        fitted.width / previous.fitted.width,
        fitted.height / previous.fitted.height,
      );
      _tc.move(_zoom.value, shift * _zoom.value);
    }
    _tc.addListener(_syncZoom);
    WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
  }

  void _adjustView(
    int generation, {
    double? zoom,
    double zoomBy = 0,
    Offset pan = Offset.zero,
  }) {
    if (!_canUse(generation) || _picking) return;
    final s = (zoom ?? _zoom.value + zoomBy).clamp(1.0, 4.0);
    final c = _tc.viewport.center(Offset.zero);
    // Keep the scene point under the centre, including after a touch pan.
    final shift = (c - _tc.toScene(c)) * s + pan.scale(c.dx, c.dy);
    _tc.move(s, shift);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.card == null) {
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Loading workout card',
        ),
      );
    }
    final page = _pagesOfCard[_index];
    final n = _pagesOfCard.length;
    final generation = _generation;
    final colors = FsColors.of(context);
    final controls = CallbackShortcuts(
      bindings: {
        if (_picking)
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              _closePicker(generation),
        if (!_picking) ...{
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _go(-1, generation),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _go(1, generation),
          const SingleActivator(
            LogicalKeyboardKey.arrowLeft,
            shift: true,
          ): () =>
              _adjustView(generation, pan: const Offset(1, 0)),
          const SingleActivator(
            LogicalKeyboardKey.arrowRight,
            shift: true,
          ): () =>
              _adjustView(generation, pan: const Offset(-1, 0)),
          const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): () =>
              _adjustView(generation, pan: const Offset(0, 1)),
          const SingleActivator(
            LogicalKeyboardKey.arrowDown,
            shift: true,
          ): () =>
              _adjustView(generation, pan: const Offset(0, -1)),
          const SingleActivator(LogicalKeyboardKey.equal): () =>
              _adjustView(generation, zoomBy: 0.5),
          const SingleActivator(LogicalKeyboardKey.minus): () =>
              _adjustView(generation, zoomBy: -0.5),
          const SingleActivator(LogicalKeyboardKey.digit0): () =>
              _adjustView(generation, zoom: 1),
        },
      },
      child: Focus(
        focusNode: _focus,
        skipTraversal: true,
        autofocus: true,
        child: _picking
            ? FocusTraversalGroup(
                policy: WidgetOrderTraversalPolicy(),
                child: _liftPicker(widget.card!, colors),
              )
            : Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        _resize(c.biggest, Size(_width, page.height));
                        return Semantics(
                          container: true,
                          image: true,
                          label: page.lines.map((l) => l.text).join('\n'),
                          child: InteractiveViewer(
                            key: ValueKey((_index, _tc)),
                            transformationController: _tc,
                            onInteractionStart: _tc.beginGesture,
                            onInteractionEnd: _tc.endGesture,
                            maxScale: 4,
                            child: SizedBox.expand(
                              child: FittedBox(
                                child: RepaintBoundary(
                                  key: const ValueKey('fs-card-image'),
                                  child: CustomPaint(
                                    size: Size(_width, page.height),
                                    painter: _CardPainter(page, colors),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (n > 1)
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous page',
                          icon: const Icon(Icons.chevron_left),
                          onPressed: _index > 0
                              ? () => _go(-1, generation)
                              : null,
                        ),
                        Expanded(
                          child: Tooltip(
                            message: 'Jump to lift',
                            child: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: colors.text,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                              ),
                              onPressed: () => _openPicker(generation),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        '${_index + 1} / $n',
                                        semanticsLabel:
                                            'Page ${_index + 1} of $n',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.arrow_drop_down),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next page',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: _index + 1 < n
                              ? () => _go(1, generation)
                              : null,
                        ),
                      ],
                    ),
                  Row(
                    children: [
                      Tooltip(
                        message: 'Pan when zoomed with Shift + arrow keys',
                        child: Icon(Icons.zoom_in, color: colors.textMuted),
                      ),
                      Expanded(
                        child: ValueListenableBuilder<double>(
                          valueListenable: _zoom,
                          builder: (context, zoom, _) => Slider(
                            min: 1,
                            max: 4,
                            divisions: 6,
                            activeColor: colors.highlight,
                            value: zoom,
                            semanticFormatterCallback: (v) =>
                                'Zoom ${(v * 100).round()} percent',
                            onChanged: (scale) =>
                                _adjustView(generation, zoom: scale),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Reset zoom',
                        icon: const Icon(Icons.zoom_out_map),
                        onPressed: () => _adjustView(generation, zoom: 1),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
    return PopScope<void>(
      canPop: !_picking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closePicker(generation);
      },
      child: controls,
    );
  }
}
