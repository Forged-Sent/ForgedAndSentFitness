import 'package:flutter/material.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_typography_workout.dart';
import '../../devotional/domain/devotional.dart';
import '../../devotional/presentation/verse_in_two_translations.dart';

/// Shown once on a day whose every box he could check is checked: [line],
/// the verse of [verse], and a button that closes it.
Future<void> showFullDayDialog(
  BuildContext context, {
  required String line,
  required Devotional? verse,
}) => showFsDialog<void>(
  context,
  builder: (BuildContext context) => FsDialog(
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
        line,
        style: FsWorkoutText.dialogBody.copyWith(
          color: FsColors.of(context).text,
        ),
      ),
      if (verse != null) ...<Widget>[
        const SizedBox(height: 16),
        VerseInTwoTranslations(reading: verse),
      ],
    ],
  ),
);
