import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'fs_balanced.dart';
import 'fs_colors.dart';
import 'fs_icons.dart';
import 'fs_label_caps.dart';
import 'fs_tag.dart';
import 'fs_tokens.dart';
import 'fs_typography.dart';
import 'fs_whole_words.dart';

/// The round buttons a hero header can show, in the prototype's order.
enum FsHeroActionKind { search, help, journal, tags, profile }

/// One round button in a hero header.
///
/// With a null [onPressed] the button is drawn but does nothing and is hidden
/// from screen readers. That is every button in step S0: their behavior comes
/// with the features they open.
@immutable
class FsHeroAction {
  const FsHeroAction(this.kind, {required this.label, this.onPressed});

  final FsHeroActionKind kind;

  /// What a screen reader says, for example "New journal entry".
  final String label;

  final VoidCallback? onPressed;
}

/// Lets the app give the round search button a handler without the design
/// package knowing what it opens. A search button whose [FsHeroAction] has
/// no `onPressed` uses this scope's [onSearch], if there is one; without a
/// scope it stays drawn and does nothing.
class FsHeroActionScope extends InheritedWidget {
  const FsHeroActionScope({
    super.key,
    required this.onSearch,
    required super.child,
  });

  /// Called with the button's own context.
  final void Function(BuildContext context) onSearch;

  /// The handler of the nearest scope, or null.
  static void Function(BuildContext context)? maybeSearchOf(
    BuildContext context,
  ) =>
      context.dependOnInheritedWidgetOfExactType<FsHeroActionScope>()?.onSearch;

  @override
  bool updateShouldNotify(FsHeroActionScope oldWidget) =>
      onSearch != oldWidget.onSearch;
}

/// The header of a top-level page: the mountain photograph under a dark
/// wash, a small caps line, the page title and round action buttons.
///
/// It looks the same in both themes, as it does in the prototype
/// (`header.hero`).
class FsHeroHeader extends StatelessWidget {
  const FsHeroHeader({
    super.key,
    required this.title,
    this.kicker,
    this.subtitle,
    this.note,
    this.actions = const <FsHeroAction>[],
    this.large = false,
  });

  /// The bundled photograph, with a 2.0x variant beside it.
  static const String photoAsset = 'assets/images/hero_mountain.jpg';

  final String title;

  /// The small caps line above the title.
  final String? kicker;

  /// The line under the title: Today's mission line. Its lines are
  /// balanced, as the prototype's are.
  final String? subtitle;

  /// A second small caps line, set to the left of the buttons. Today shows
  /// the streak here. Used by the [large] layout only.
  final String? note;

  final List<FsHeroAction> actions;

  /// Today's layout: a larger title, with the buttons on their own row
  /// under the small caps line.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final kickerText = kicker == null
        ? null
        : FsLabelCaps(
            kicker!,
            style: FsText.kicker,
            color: FsColors.heroKicker,
          );
    final search =
        actions.any((action) => action.kind == FsHeroActionKind.search)
        ? FsHeroActionScope.maybeSearchOf(context)
        : null;
    final buttons = actions.isEmpty
        ? null
        : _HeroActions(actions: actions, onSearch: search);
    final actionInset = buttons?.verticalInset ?? 0;
    // The target can use existing space above and below the visible row.
    final useKickerGap = large && kickerText != null;
    final heroTop = FsSpacing.heroTop - (useKickerGap ? 0 : actionInset);

    final List<Widget> lines;
    if (large) {
      lines = <Widget>[
        if (kickerText != null) kickerText,
        if (kickerText != null && (buttons != null || note != null))
          SizedBox(height: 12 - actionInset),
        if (buttons != null || note != null)
          _NoteAndActions(note: note, buttons: buttons),
      ];
    } else {
      // The prototype centers the small caps line against the buttons only on
      // pages that have the search and help buttons. Where they are absent
      // (Walk), it sets the line on the buttons' text baseline, which puts it
      // lower: 17 points down in the prototype's layout, plus 1 for where
      // Flutter places a line within its height.
      final centered =
          buttons == null ||
          actions.any(
            (FsHeroAction action) =>
                action.kind == FsHeroActionKind.search ||
                action.kind == FsHeroActionKind.help,
          );
      lines = <Widget>[
        if (kickerText != null || buttons != null)
          Row(
            crossAxisAlignment: centered
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: kickerText == null
                    ? const SizedBox.shrink()
                    : centered
                    ? kickerText
                    : Padding(
                        padding: EdgeInsets.only(top: 18 + actionInset),
                        child: kickerText,
                      ),
              ),
              if (buttons != null) ...<Widget>[
                SizedBox(width: math.max(0, 12 - buttons.leadingInset)),
                buttons,
              ],
            ],
          ),
      ];
    }

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        FsSpacing.page,
        heroTop,
        FsSpacing.page,
        FsSpacing.heroBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ...lines,
          if (lines.isNotEmpty)
            SizedBox(height: FsSpacing.heroGap - actionInset),
          Semantics(
            header: true,
            // Every word of the title stays whole: where one is wider than
            // the room at the largest text sizes, the whole title is drawn
            // smaller, just enough for it to fit (record
            // `2026-12-11-page-titles-that-break-inside-a-word`, A). Where
            // every word fits, as at the default size, it is a plain Text.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) =>
                  FsWholeWords(
                    title.toUpperCase(),
                    semanticsLabel: title,
                    width: constraints.maxWidth,
                    style: (large ? FsText.heroTitleLarge : FsText.heroTitle)
                        .copyWith(color: FsColors.heroInk),
                  ),
            ),
          ),
          if (subtitle != null) ...<Widget>[
            const SizedBox(height: FsSpacing.heroGap),
            // The prototype balances this line (`.mission`, `text-wrap:
            // balance`).
            FsBalanced(
              child: Text(
                subtitle!.toUpperCase(),
                semanticsLabel: subtitle,
                style: FsText.heroSubtitle.copyWith(color: FsColors.heroSubtle),
              ),
            ),
          ],
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRect(
          child: Stack(
            children: <Widget>[
              const Positioned.fill(child: FsHeroBackdrop()),
              content,
            ],
          ),
        ),
        const ColoredBox(
          color: FsColors.gold,
          child: SizedBox(height: FsSizes.heroRule),
        ),
      ],
    );
  }
}

/// The second small caps line of the large layout with the round buttons:
/// Today's streak line, to the left of the buttons.
///
/// Where a word of the line is wider than the room the buttons leave, as
/// "YESTERDAY." is on a narrow screen at the largest text sizes, the line
/// takes a row of its own above the buttons, the whole width, so no word
/// is broken in two (decision Workout-Q21). Where every word fits beside
/// the buttons, this is the one row it always was.
class _NoteAndActions extends StatelessWidget {
  const _NoteAndActions({required this.note, required this.buttons});

  final String? note;
  final _HeroActions? buttons;

  /// The space between the line and the buttons, beside or above them.
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final line = note == null
        ? null
        : FsLabelCaps(note!, style: FsText.kicker, color: FsColors.heroKicker);
    final buttons = this.buttons;
    final gap = math.max(0.0, _gap - (buttons?.leadingInset ?? 0));
    final beside = Row(
      children: <Widget>[
        Expanded(child: line ?? const SizedBox.shrink()),
        if (buttons != null) ...<Widget>[SizedBox(width: gap), buttons],
      ],
    );
    if (line == null || buttons == null) return beside;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final room = constraints.maxWidth - gap - buttons.width;
        final widest = FsWholeWords.widestWord(
          context,
          note!.toUpperCase(),
          FsText.kicker,
        );
        if (widest <= room) return beside;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            line,
            const SizedBox(height: _gap),
            Align(alignment: AlignmentDirectional.centerEnd, child: buttons),
          ],
        );
      },
    );
  }
}

/// The header of a reading: the same photograph and wash as [FsHeroHeader],
/// over a month line, the date set as scripture, the reading's headline
/// and tags, and a line about the month. The prototype's `.devo-head`.
class FsReadingHeader extends StatelessWidget {
  const FsReadingHeader({
    super.key,
    required this.kicker,
    required this.title,
    this.series,
    this.headline,
    this.tags = const <FsTag>[],
    this.note,
  });

  /// The small caps line above the date, for example
  /// "November · Gratitude and Contentment".
  final String kicker;

  /// The date, for example "November 12".
  final String title;

  /// The series the reading belongs to, where it has one.
  final String? series;

  /// The reading's headline, under the date.
  final String? headline;

  /// The reading's tags, under the headline.
  final List<FsTag> tags;

  /// The month's one-line tag.
  final String? note;

  /// The space between two lines of the header that have no margin of
  /// their own. The prototype's `.devo-head` gap.
  static const double _gap = 6;

  @override
  Widget build(BuildContext context) {
    // Each line with the margin the prototype gives it above and below.
    // The space between two lines is the gap plus the margins that meet.
    final lines = <({Widget child, double above, double below})>[
      if (kicker.isNotEmpty)
        (
          child: FsLabelCaps(kicker, color: FsColors.heroKicker),
          above: 0,
          below: 0,
        ),
      (
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: FsText.readingTitle.copyWith(color: FsColors.heroInk),
          ),
        ),
        above: 0,
        below: 0,
      ),
      if (series != null && series!.isNotEmpty)
        (
          child: Text(
            series!.toUpperCase(),
            semanticsLabel: series,
            style: FsText.readingSeries.copyWith(color: FsColors.heroSubtle),
          ),
          above: 2,
          below: 6,
        ),
      if (headline != null && headline!.isNotEmpty)
        (
          // The prototype balances this text's lines (`text-wrap: balance`).
          child: FsBalanced(
            child: Text(
              headline!.toUpperCase(),
              semanticsLabel: headline,
              style: FsText.readingHeadline.copyWith(color: FsColors.heroInk),
            ),
          ),
          above: 2,
          below: 4,
        ),
      if (tags.isNotEmpty)
        (
          child: Wrap(spacing: 6, runSpacing: 6, children: tags),
          above: 2,
          below: 4,
        ),
      if (note != null && note!.isNotEmpty)
        (
          child: Text(
            note!,
            style: FsText.bodySmall.copyWith(color: FsColors.heroSubtle),
          ),
          above: 0,
          below: 0,
        ),
    ];

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        FsSpacing.heroTop,
        FsSpacing.page,
        FsSpacing.heroBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < lines.length; i++) ...<Widget>[
            if (i > 0)
              SizedBox(height: _gap + lines[i - 1].below + lines[i].above),
            lines[i].child,
          ],
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRect(
          child: Stack(
            children: <Widget>[
              const Positioned.fill(child: FsHeroBackdrop()),
              content,
            ],
          ),
        ),
        const ColoredBox(
          color: FsColors.gold,
          child: SizedBox(height: FsSizes.heroRule),
        ),
      ],
    );
  }
}

/// Photograph, dark wash, then the two drawn ridges along the bottom.
class FsHeroBackdrop extends StatelessWidget {
  const FsHeroBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          FsHeroHeader.photoAsset,
          fit: BoxFit.cover,
          // The prototype positions the photo at "center 44%".
          alignment: const Alignment(0, -0.12),
          excludeFromSemantics: true,
          errorBuilder: (context, error, stackTrace) =>
              const ColoredBox(color: FsColors.night),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[FsColors.heroScrimStart, FsColors.heroScrimEnd],
            ),
          ),
        ),
        // The prototype's `.hero-mtn`: the bottom 62% of the header.
        const FractionallySizedBox(
          alignment: Alignment.bottomCenter,
          heightFactor: 0.62,
          child: CustomPaint(painter: _RidgePainter()),
        ),
      ],
    );
  }
}

/// The prototype's two mountain silhouettes, drawn in a 300x120 box that is
/// stretched to the space it is given.
class _RidgePainter extends CustomPainter {
  const _RidgePainter();

  // M0 120V70l30-22 22 14 40-38 30 26 26-18 44 40 30-20 34 24 44-30v74z
  static const List<Offset> _far = <Offset>[
    Offset(30, -22),
    Offset(22, 14),
    Offset(40, -38),
    Offset(30, 26),
    Offset(26, -18),
    Offset(44, 40),
    Offset(30, -20),
    Offset(34, 24),
    Offset(44, -30),
  ];

  // M0 120V92l40-14 34 10 46-24 40 22 38-12 52 18 50-16v44z
  static const List<Offset> _near = <Offset>[
    Offset(40, -14),
    Offset(34, 10),
    Offset(46, -24),
    Offset(40, 22),
    Offset(38, -12),
    Offset(52, 18),
    Offset(50, -16),
  ];

  static Path _ridge(double startY, List<Offset> steps) {
    final path = Path()
      ..moveTo(0, 120)
      ..lineTo(0, startY);
    for (final step in steps) {
      path.relativeLineTo(step.dx, step.dy);
    }
    return path
      ..lineTo(300, 120)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300, size.height / 120);
    canvas.drawPath(_ridge(70, _far), Paint()..color = FsColors.heroRidgeFar);
    canvas.drawPath(_ridge(92, _near), Paint()..color = FsColors.heroRidgeNear);
  }

  @override
  bool shouldRepaint(_RidgePainter oldDelegate) => false;
}

class _HeroActions extends StatelessWidget {
  const _HeroActions({required this.actions, required this.onSearch});

  final List<FsHeroAction> actions;
  final void Function(BuildContext context)? onSearch;

  static const double _targetSize = 48;

  bool _enabled(FsHeroAction action) =>
      action.onPressed != null ||
      (action.kind == FsHeroActionKind.search && onSearch != null);

  double _extraWidth(int index) {
    final action = actions[index];
    return _enabled(action)
        ? _targetSize - _HeroRoundButton.sizeOf(action.kind)
        : 0;
  }

  // Keep the final circle flush with the page inset.
  double _trailing(int index) =>
      index == actions.length - 1 ? 0 : _extraWidth(index) / 2;

  double _leading(int index) => _extraWidth(index) - _trailing(index);

  double get leadingInset => _leading(0);

  double get verticalInset {
    if (!actions.any(_enabled)) return 0;
    final circleHeight = actions
        .map((action) => _HeroRoundButton.sizeOf(action.kind))
        .reduce(math.max);
    return (_targetSize - circleHeight) / 2;
  }

  double _gapBefore(int index) {
    final gap = actions[index - 1].kind == FsHeroActionKind.journal
        ? 16.0
        : 10.0;
    return math.max(0, gap - _trailing(index - 1) - _leading(index));
  }

  double get width {
    var width = 0.0;
    for (var i = 0; i < actions.length; i++) {
      if (i > 0) width += _gapBefore(i);
      width += _HeroRoundButton.sizeOf(actions[i].kind) + _extraWidth(i);
    }
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final search = onSearch;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) SizedBox(width: _gapBefore(i)),
          _HeroRoundButton(
            action: actions[i],
            leadingInset: _leading(i),
            trailingInset: _trailing(i),
            onPressed:
                actions[i].onPressed ??
                (actions[i].kind == FsHeroActionKind.search && search != null
                    ? () => search(context)
                    : null),
          ),
        ],
      ],
    );
  }
}

class _HeroRoundButton extends StatelessWidget {
  const _HeroRoundButton({
    required this.action,
    required this.leadingInset,
    required this.trailingInset,
    required this.onPressed,
  });

  final FsHeroAction action;
  final double leadingInset;
  final double trailingInset;
  final VoidCallback? onPressed;

  /// The width and height of the round button of [kind].
  static double sizeOf(FsHeroActionKind kind) => switch (kind) {
    FsHeroActionKind.search || FsHeroActionKind.help => 30,
    FsHeroActionKind.journal || FsHeroActionKind.tags => 34,
    FsHeroActionKind.profile => 40,
  };

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);

    final size = sizeOf(action.kind);
    final Color ring;
    final Color fill;
    final Widget glyph;
    switch (action.kind) {
      case FsHeroActionKind.search:
        ring = FsColors.heroButtonRing;
        fill = const Color(0x00000000);
        glyph = const FsIcon(
          FsIcons.search,
          size: 16,
          color: FsColors.heroButtonInk,
        );
      case FsHeroActionKind.help:
        ring = FsColors.heroButtonRing;
        fill = const Color(0x00000000);
        glyph = Text(
          'i',
          textScaler: TextScaler.noScaling,
          style: FsText.scripture.copyWith(
            fontSize: 16,
            height: 1,
            color: FsColors.heroButtonInk,
          ),
        );
      case FsHeroActionKind.journal:
        ring = colors.highlight;
        fill = const Color(0x00000000);
        glyph = FsIcon(FsIcons.journal, size: 20, color: colors.accent);
      case FsHeroActionKind.tags:
        ring = FsColors.heroButtonRing;
        fill = const Color(0x00000000);
        glyph = const FsIcon(
          FsIcons.bell,
          size: 17,
          color: FsColors.heroButtonInk,
        );
      case FsHeroActionKind.profile:
        ring = FsColors.gold;
        fill = colors.surfaceRaised;
        glyph = FsIcon(FsIcons.person, size: 20, color: colors.text);
    }

    final circle = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 1.5),
      ),
      child: glyph,
    );

    if (onPressed == null) {
      return ExcludeSemantics(child: circle);
    }
    return Semantics(
      key: ValueKey<String>('fs-hero-${action.kind.name}'),
      container: true,
      button: true,
      label: action.label,
      // This node stands in for the glyph under it, so it carries the tap.
      excludeSemantics: true,
      onTap: onPressed,
      child: InkResponse(
        onTap: onPressed,
        radius: size / 2 + 6,
        child: SizedBox(
          height: _HeroActions._targetSize,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: leadingInset,
              end: trailingInset,
            ),
            child: Center(widthFactor: 1, child: circle),
          ),
        ),
      ),
    );
  }
}
