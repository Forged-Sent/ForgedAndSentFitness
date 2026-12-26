import 'package:flutter/material.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_typography_workout.dart';
import '../../devotional/domain/devotional.dart';
import '../../devotional/presentation/verse_in_two_translations.dart';

/// Shown once on a day whose every box he could check is checked: [line],
/// the verse of [verse], and a button that closes it. [onShown] is called
/// once, when the dialog has come up whole.
Future<void> showFullDayDialog(
  BuildContext context, {
  required String line,
  required Devotional? verse,
  required VoidCallback onShown,
}) => showFsDialog<void>(
  context,
  builder: (BuildContext context) =>
      _FullDayDialog(line: line, verse: verse, onShown: onShown),
);

class _FullDayDialog extends StatefulWidget {
  const _FullDayDialog({
    required this.line,
    required this.verse,
    required this.onShown,
  });

  final String line;
  final Devotional? verse;
  final VoidCallback onShown;

  @override
  State<_FullDayDialog> createState() => _FullDayDialogState();
}

class _FullDayDialogState extends State<_FullDayDialog> {
  Animation<double>? _comingUp;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comingUp != null) return;
    final comingUp = ModalRoute.of(context)!.animation!;
    _comingUp = comingUp..addStatusListener(_status);
    _status(comingUp.status);
  }

  bool _told = false;

  void _status(AnimationStatus status) {
    if (_told || status != AnimationStatus.completed) return;
    _told = true;
    widget.onShown();
  }

  @override
  void dispose() {
    _comingUp?.removeStatusListener(_status);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FsDialog(
      key: const ValueKey<String>('fs-full-day-dialog'),
      title: 'Mission complete',
      actions: <Widget>[
        FsButton(
          key: const ValueKey<String>('fs-full-day-close'),
          label: 'Onward',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      children: <Widget>[
        Text(
          widget.line,
          style: FsWorkoutText.dialogBody.copyWith(
            color: FsColors.of(context).text,
          ),
        ),
        if (widget.verse case final verse?) ...<Widget>[
          const SizedBox(height: 16),
          VerseInTwoTranslations(reading: verse),
        ],
      ],
    );
  }
}
