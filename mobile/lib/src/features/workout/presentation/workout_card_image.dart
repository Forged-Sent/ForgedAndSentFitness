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
  for (final lift in card.exercises) {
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

class _WorkoutCardImageState extends State<WorkoutCardImage> {
  final _tc = TransformationController();
  late List<_Page> _pagesOfCard;
  int _index = 0;
  Size _size = Size.zero;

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
          next.asMap().entries.every(
            (p) => listEquals(p.value.lines, _pagesOfCard[p.key].lines),
          );
      _pagesOfCard = next;
      if (!same) {
        _index = 0;
        _tc.value = Matrix4.identity();
      }
    }
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _pagesOfCard.length) return;
    _tc.value = Matrix4.identity();
    setState(() => _index = next);
  }

  void _zoom(double scale) {
    final s = scale.clamp(1.0, 4.0);
    final c = _size.center(Offset.zero);
    _tc.value = Matrix4.identity()
      ..setEntry(0, 0, s)
      ..setEntry(1, 1, s)
      ..setEntry(0, 3, c.dx * (1 - s))
      ..setEntry(1, 3, c.dy * (1 - s));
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
    final colors = FsColors.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.equal): () =>
            _zoom(_tc.value.getMaxScaleOnAxis() + 0.5),
        const SingleActivator(LogicalKeyboardKey.minus): () =>
            _zoom(_tc.value.getMaxScaleOnAxis() - 0.5),
        const SingleActivator(LogicalKeyboardKey.digit0): () => _zoom(1),
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  _size = c.biggest;
                  return Semantics(
                    container: true,
                    image: true,
                    label: page.lines.map((l) => l.text).join('\n'),
                    child: InteractiveViewer(
                      key: ValueKey(_index),
                      transformationController: _tc,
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
                    onPressed: _index > 0 ? () => _go(-1) : null,
                  ),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        '${_index + 1} / $n',
                        semanticsLabel: 'Page ${_index + 1} of $n',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next page',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _index + 1 < n ? () => _go(1) : null,
                  ),
                ],
              ),
            Row(
              children: [
                Icon(Icons.zoom_in, color: colors.textMuted),
                Expanded(
                  child: ValueListenableBuilder<Matrix4>(
                    valueListenable: _tc,
                    builder: (context, m, _) => Slider(
                      min: 1,
                      max: 4,
                      divisions: 6,
                      activeColor: colors.highlight,
                      value: m.getMaxScaleOnAxis().clamp(1.0, 4.0),
                      semanticFormatterCallback: (v) =>
                          'Zoom ${(v * 100).round()} percent',
                      onChanged: _zoom,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Reset zoom',
                  icon: const Icon(Icons.zoom_out_map),
                  onPressed: () => _zoom(1),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
