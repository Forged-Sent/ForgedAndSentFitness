import 'package:flutter/material.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_label_caps.dart';
import '../domain/challenge_guide.dart';

/// The guide has only 52 choices. Build all of them so the highlighted
/// week can be revealed without estimating how tall large text will be.
Future<int?> pickGuideWeek(
  BuildContext context,
  ChallengeGuide guide,
  int current,
) {
  final selected = GlobalKey();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final target = selected.currentContext;
    if (target != null) Scrollable.ensureVisible(target, alignment: 0.5);
  });

  return showFsDialog<int>(
    context,
    builder: (context) {
      final seasons = <String, List<ChallengeWeek>>{};
      for (final week in guide.weeks) {
        (seasons[week.seasonName] ??= []).add(week);
      }
      return FsDialog(
        title: 'Choose a week',
        children: [
          for (final season in seasons.entries) ...[
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: FsLabelCaps(
                season.key,
                color: FsColors.of(context).accent,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final week in season.value)
                  ConstrainedBox(
                    key: week.number == current ? selected : null,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    child: FsButton.mini(
                      key: ValueKey<String>('fs-guide-week-${week.number}'),
                      label: '${week.number}',
                      selected: week.number == current,
                      semanticLabel: 'Week ${week.number}, ${week.seasonName}',
                      onPressed: () => Navigator.of(context).pop(week.number),
                    ),
                  ),
              ],
            ),
          ],
        ],
        actions: [
          FsButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    },
  );
}
