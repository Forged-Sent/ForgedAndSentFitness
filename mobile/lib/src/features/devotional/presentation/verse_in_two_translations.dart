import 'package:flutter/material.dart';

import '../../../design/fs_colors.dart';
import '../../../design/fs_scripture.dart';
import '../../../design/fs_segmented.dart';
import '../../../design/fs_typography.dart';
import '../domain/devotional.dart';

/// The verse of a bundled reading, outside the reading itself, under
/// decision Q7 as a whole: it opens in the BSB every time, a BSB and ESV
/// tab switches it, the translation's notice stands under it, and a verse
/// whose ESV text is not bundled says so and shows no ESV notice.
class VerseInTwoTranslations extends StatefulWidget {
  const VerseInTwoTranslations({super.key, required this.reading});

  /// The bundled reading the verse belongs to. Only its verse is shown.
  final Devotional reading;

  @override
  State<VerseInTwoTranslations> createState() => _VerseInTwoTranslationsState();
}

class _VerseInTwoTranslationsState extends State<VerseInTwoTranslations> {
  Translation _translation = Translation.bsb;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final verse = widget.reading.textIn(_translation);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FsSegmented<Translation>(
            selected: _translation,
            onChanged: (Translation value) =>
                setState(() => _translation = value),
            segments: const <FsSegment<Translation>>[
              FsSegment<Translation>(
                value: Translation.bsb,
                label: 'BSB',
                hint: 'Berean Standard Bible',
              ),
              FsSegment<Translation>(
                value: Translation.esv,
                label: 'ESV',
                hint: 'English Standard Version',
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (verse == null)
          Text(
            ScriptureNotices.esvLimitReached,
            style: FsText.body.copyWith(color: colors.textMuted),
          )
        else ...<Widget>[
          FsScripture(
            text: verse,
            reference: widget.reading.reference,
            translation: _translation.label,
          ),
          const SizedBox(height: 8),
          Text(
            ScriptureNotices.of(_translation),
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ],
    );
  }
}
