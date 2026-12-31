import 'package:flutter/material.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_typography.dart';
import '../../../design/fs_typography_workout.dart';
import '../data/seed_alternates.dart' show swapDisclaimer;
import '../domain/workout_swap.dart';

/// What the list says of every swap, after the seed's own line.
const String swapNotCheckedNotice =
    'The app does not check a swap against an injury or a limit of yours.';

/// Asks which of [groups] he does in place of the lift named [name]. Null
/// [groups] means the list could not be read, and the dialog says so.
/// Answers null if he keeps the lift.
Future<SwapLift?> showSwapDialog(
  BuildContext context,
  String name,
  List<SwapGroup>? groups,
) => showFsDialog<SwapLift>(
  context,
  builder: (BuildContext context) => _SwapDialog(name: name, groups: groups),
);

class _SwapDialog extends StatelessWidget {
  const _SwapDialog({required this.name, required this.groups});

  final String name;
  final List<SwapGroup>? groups;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final groups = this.groups;
    final small = FsText.bodySmall.copyWith(color: colors.textMuted);
    return FsDialog(
      kicker: 'For this workout only',
      title: 'In place of $name',
      actions: <Widget>[
        FsButton.ghost(
          key: const ValueKey<String>('fs-swap-keep'),
          label: 'Keep it as it is',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      children: <Widget>[
        if (groups == null || groups.isEmpty)
          Text(
            'The alternates could not be loaded. Try again.',
            key: const ValueKey<String>('fs-swap-unavailable'),
            style: FsWorkoutText.dialogBody.copyWith(color: colors.text),
          )
        else ...<Widget>[
          Text(
            'Next week the plan\u2019s lift is back. $swapDisclaimer '
            '$swapNotCheckedNotice',
            style: small,
          ),
          for (final (g, group) in groups.indexed) ...<Widget>[
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: FsLabelCaps(
                group.title,
                style: FsWorkoutText.summaryHead,
                color: colors.highlight,
              ),
            ),
            const SizedBox(height: 2),
            Text(group.note, style: small),
            for (final (i, lift) in group.lifts.indexed) ...<Widget>[
              const SizedBox(height: 8),
              FsButton.ghost(
                key: ValueKey<String>('fs-swap-option-$g-$i'),
                label: lift.name,
                semanticLabel: 'Do ${lift.name} in place of $name',
                onPressed: () => Navigator.of(context).pop(lift),
              ),
            ],
          ],
        ],
      ],
    );
  }
}
