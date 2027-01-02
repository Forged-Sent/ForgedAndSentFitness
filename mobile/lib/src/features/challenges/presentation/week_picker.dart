import 'package:flutter/material.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_tokens.dart';
import '../domain/challenge_guide.dart';

Future<int?> pickGuideWeek(
  BuildContext context,
  ChallengeGuide guide,
  int current,
) => showFsDialog<int>(
  context,
  builder: (context) => _WeekPicker(guide: guide, current: current),
);

class _WeekPicker extends StatefulWidget {
  const _WeekPicker({required this.guide, required this.current});

  final ChallengeGuide guide;
  final int current;

  @override
  State<_WeekPicker> createState() => _WeekPickerState();
}

class _WeekPickerState extends State<_WeekPicker> {
  final _traversal = WidgetOrderTraversalPolicy(
    requestFocusCallback:
        (node, {alignmentPolicy, alignment, duration, curve}) {
          final target = node.context;
          if (target == null) return;
          node.requestFocus();
          // The next control can be above or below the viewport after a jump,
          // manual scroll, or wrap to the other end of the tab order.
          Scrollable.ensureVisible(
            target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          );
          Scrollable.ensureVisible(
            target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        },
  );
  final _selected = GlobalKey();
  final _seasons = <String, List<ChallengeWeek>>{};
  final _headings = <String, GlobalKey>{};
  bool _choosingSeason = false;

  bool get _isCurrent => mounted && ModalRoute.of(context)?.isCurrent == true;

  @override
  void initState() {
    super.initState();
    for (final week in widget.guide.weeks) {
      (_seasons[week.seasonName] ??= []).add(week);
    }
    for (final season in _seasons.keys) {
      _headings[season] = GlobalKey();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selected.currentContext;
      if (_isCurrent && target != null) {
        Scrollable.ensureVisible(target, alignment: 0.5);
      }
    });
  }

  void _close([int? selection]) {
    if (_isCurrent) Navigator.of(context).pop(selection);
  }

  Future<void> _jumpToSeason() async {
    if (!_isCurrent || _choosingSeason) return;
    _choosingSeason = true;
    final destination = await showFsDialog<String>(
      context,
      builder: (menuContext) {
        void close([String? season]) {
          if (menuContext.mounted &&
              ModalRoute.of(menuContext)?.isCurrent == true) {
            Navigator.of(menuContext).pop(season);
          }
        }

        return FsDialog(
          title: 'Jump to season',
          children: [
            for (final season in _seasons.entries) ...[
              FsButton.ghost(
                label:
                    '${season.key}, weeks ${season.value.first.number}–${season.value.last.number}',
                onPressed: () => close(season.key),
              ),
              const SizedBox(height: 8),
            ],
          ],
          actions: [FsButton.ghost(label: 'Cancel', onPressed: close)],
        );
      },
    );
    _choosingSeason = false;
    if (!_isCurrent || destination == null) return;

    final target = _headings[destination]?.currentContext;
    if (target == null) return;
    Focus.of(target).requestFocus();
    await Scrollable.ensureVisible(target);
  }

  @override
  Widget build(BuildContext context) {
    // Build all 52 choices to reveal a week or season without estimating
    // the height of scaled text. Keep the jump action outside that scroll.
    return FocusTraversalGroup(
      policy: _traversal,
      child: Focus(
        // Start traversal inside the group without moving the selected week.
        autofocus: true,
        skipTraversal: true,
        includeSemantics: false,
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: Column(
            children: [
              Expanded(
                child: FsDialog(
                  title: 'Choose a week',
                  children: [
                    for (final season in _seasons.entries) ...[
                      const SizedBox(height: 16),
                      Focus(
                        skipTraversal: true,
                        child: Semantics(
                          key: _headings[season.key],
                          header: true,
                          child: FsLabelCaps(
                            season.key,
                            color: FsColors.of(context).accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final week in season.value)
                            ConstrainedBox(
                              key: week.number == widget.current
                                  ? _selected
                                  : null,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              child: FsButton.mini(
                                key: ValueKey<String>(
                                  'fs-guide-week-${week.number}',
                                ),
                                label: '${week.number}',
                                selected: week.number == widget.current,
                                semanticLabel:
                                    'Week ${week.number}, ${week.seasonName}',
                                onPressed: () => _close(week.number),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                  actions: [FsButton.ghost(label: 'Cancel', onPressed: _close)],
                ),
              ),
              if (_seasons.length > 1)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      FsSpacing.page,
                      0,
                      FsSpacing.page,
                      FsSpacing.page,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: SizedBox(
                        width: double.infinity,
                        child: FsButton(
                          label: 'Seasons',
                          semanticLabel: 'Seasons, jump to season',
                          onPressed: _jumpToSeason,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
