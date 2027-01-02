import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_scripture.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_segmented.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../devotional/data/devotional_library.dart';
import '../../devotional/domain/devotional.dart';
import '../data/coach_brief.dart';
import '../data/gym_basics.dart';

/// The program's notes for someone new to the gym. Read-only: nothing is
/// stored or tracked, and everything shown is bundled with the app.
Future<void> showGymBasics(BuildContext context) =>
    _showCoachSheet(context, const GymBasicsSheet());

/// The original plan's brief for one workout, in the same read-only sheet.
Future<void> showWorkoutBrief(
  BuildContext context,
  CoachBrief brief, {
  required bool Function(ModalRoute<void>, WidgetRef) attach,
}) => _showCoachSheet(context, GymBasicsSheet(brief: brief), attach: attach);

Future<void> _showCoachSheet(
  BuildContext context,
  GymBasicsSheet sheet, {
  bool Function(ModalRoute<void>, WidgetRef)? attach,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: FsColors.of(context).background,
  builder: (context) {
    if (attach == null) return sheet;
    return Consumer(
      builder: (context, ref, _) => attach(ModalRoute.of<void>(context)!, ref)
          ? sheet
          : const SizedBox.shrink(),
    );
  },
);

class GymBasicsSheet extends ConsumerStatefulWidget {
  const GymBasicsSheet({super.key, this.brief});

  /// A workout's brief, or null for the notes for someone new to the gym.
  final CoachBrief? brief;

  @override
  ConsumerState<GymBasicsSheet> createState() => _GymBasicsSheetState();
}

class _GymBasicsSheetState extends ConsumerState<GymBasicsSheet> {
  // Held by the sheet alone, so every opening starts at the BSB.
  Translation _translation = Translation.bsb;

  bool get _current => mounted && ModalRoute.isCurrentOf(context) == true;

  void _close() {
    // Two taps can arrive before the outgoing sheet is disposed.
    if (_current) Navigator.of(context).pop();
  }

  // Tab can wrap straight from the last action to the first or back.
  // Reveal the focused endpoint even when the sheet is taller than the screen.
  Widget _edgeAction(Widget button) => Builder(
    builder: (context) => Focus(
      canRequestFocus: false,
      includeSemantics: false,
      onFocusChange: (focused) {
        if (focused &&
            _current &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional) {
          Scrollable.ensureVisible(context, alignment: 0.5);
        }
      },
      child: button,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final body = FsText.body.copyWith(color: colors.text);
    final brief = widget.brief;

    return FractionallySizedBox(
      heightFactor: 0.96,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.fromLTRB(
            FsSpacing.page,
            12,
            FsSpacing.page,
            FsSpacing.pageBottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: _edgeAction(
                  FsButton.mini(label: 'Close', onPressed: _close),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: FsSectionHead(
                  title: brief == null ? 'New to the gym?' : 'Workout brief',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const GideonShield(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Coach Gideon',
                      style: FsText.sectionTitle.copyWith(color: colors.text),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ..._scripture(colors),
              if (brief == null)
                for (final paragraph in gymBasicsParagraphs) ...[
                  const SizedBox(height: 12),
                  Text(paragraph, style: body),
                ]
              else
                ..._briefNotes(brief, colors),
              const SizedBox(height: 16),
              _edgeAction(FsButton(label: 'Got it', onPressed: _close)),
            ],
          ),
        ),
      ),
    );
  }

  /// Mission, why and focus, in that order, as the original plan has them.
  List<Widget> _briefNotes(CoachBrief brief, FsColors colors) {
    final body = FsText.body.copyWith(color: colors.text);
    final muted = FsText.bodySmall.copyWith(color: colors.textMuted);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: FsText.sectionTitle.copyWith(color: colors.text),
        ),
      ),
    );
    Widget line(String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, style: body),
    );

    return [
      const SizedBox(height: 16),
      Text(
        'From the original plan for this workout. It does not change when '
        'you swap a lift.',
        style: muted,
      ),
      const SizedBox(height: 8),
      Text(
        'Written program guidance. No one is watching your workout.',
        style: muted,
      ),
      heading('Mission'),
      line(brief.mission),
      heading('Why'),
      for (final text in brief.why) line(text),
      heading('Focus'),
      for (final text in brief.focus) line(text),
    ];
  }

  /// Judges 6:12 from the bundled readings. The notes below do not wait for
  /// it.
  List<Widget> _scripture(FsColors colors) {
    final library = ref.watch(devotionalLibraryProvider);
    final muted = FsText.bodySmall.copyWith(color: colors.textMuted);
    Devotional? reading;
    for (final day in library.value?.all ?? const <Devotional>[]) {
      if (day.reference == 'Judges 6:12') {
        reading = day;
        break;
      }
    }

    if (reading == null) {
      if (library.value == null && !library.hasError) {
        return [Text('Opening the verse…', style: muted)];
      }
      return [
        Text('The verse could not be opened.', style: muted),
        const SizedBox(height: 8),
        FsButton.ghost(
          label: 'Try again',
          onPressed: () {
            if (!_current) return;
            final current = ref.read(devotionalLibraryProvider);
            if (!identical(current, library) ||
                current.isLoading ||
                (!current.hasError && current.value == null) ||
                (current.value?.all.any(
                      (day) => day.reference == 'Judges 6:12',
                    ) ??
                    false)) {
              return;
            }
            // The bundle may hold on to a read that failed.
            ref.read(assetBundleProvider)
              ..evict(DevotionalLibrary.devotionalsAsset)
              ..evict(DevotionalLibrary.esvAsset);
            ref.invalidate(devotionalLibraryProvider);
          },
        ),
      ];
    }

    final verse = reading.textIn(_translation);
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: FsSegmented<Translation>(
          selected: _translation,
          onChanged: (value) {
            if (_current) setState(() => _translation = value);
          },
          segments: const [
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
      const SizedBox(height: 12),
      if (verse == null)
        Text(ScriptureNotices.esvLimitReached, style: muted)
      else ...[
        FsScripture(
          text: verse,
          reference: reading.reference,
          translation: _translation.label,
        ),
        const SizedBox(height: 8),
        Text(ScriptureNotices.of(_translation), style: muted),
      ],
    ];
  }
}

/// The coach's badge beside a small button that opens a workout's brief.
class WorkoutBriefButton extends StatelessWidget {
  const WorkoutBriefButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(
        width: 30,
        height: 35,
        child: FittedBox(child: GideonShield()),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: FsButton.mini(
          key: const ValueKey<String>('fs-workout-brief'),
          label: 'Workout brief',
          onPressed: onPressed,
        ),
      ),
    ],
  );
}

/// A plain shield with a G, drawn here. Decoration only.
class GideonShield extends StatelessWidget {
  const GideonShield({super.key});

  @override
  Widget build(BuildContext context) {
    final color = FsColors.of(context).highlight;
    return ExcludeSemantics(
      child: SizedBox(
        width: 48,
        height: 56,
        child: CustomPaint(
          painter: _ShieldPainter(color),
          child: Center(
            // The letter is part of the drawing, so it keeps its size.
            child: Text(
              'G',
              textScaler: TextScaler.noScaling,
              style: FsText.tally.copyWith(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final outline = Path()
      ..moveTo(width / 2, 1)
      ..lineTo(width - 1, height * 0.18)
      ..lineTo(width - 1, height * 0.55)
      ..quadraticBezierTo(width - 1, height * 0.8, width / 2, height - 1)
      ..quadraticBezierTo(1, height * 0.8, 1, height * 0.55)
      ..lineTo(1, height * 0.18)
      ..close();
    canvas.drawPath(
      outline,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ShieldPainter oldDelegate) => oldDelegate.color != color;
}
