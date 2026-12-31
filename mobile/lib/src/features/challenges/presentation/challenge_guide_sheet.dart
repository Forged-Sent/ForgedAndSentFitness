import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../application/challenge_guide_provider.dart';
import '../domain/challenge_guide.dart';
import 'challenge_finder.dart';
import 'week_picker.dart';

/// A reference to the bundled program. The selected page is not a group
/// calendar, an open submission period or a challenge result.
Future<void> showChallengeGuide(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: FsColors.of(context).background,
      builder: (_) => const ChallengeGuideSheet(),
    );

class ChallengeGuideSheet extends ConsumerStatefulWidget {
  const ChallengeGuideSheet({super.key});

  @override
  ConsumerState<ChallengeGuideSheet> createState() =>
      _ChallengeGuideSheetState();
}

class _ChallengeGuideSheetState extends ConsumerState<ChallengeGuideSheet> {
  int _page = 0;
  final _heading = GlobalKey();
  String? _selectedSlot;

  Future<void> _find(ChallengeGuide guide) async {
    final result = await findChallenge(context, guide);
    if (!mounted || result == null) return;
    setState(() {
      _page = result.week - 1;
      _selectedSlot = result.challenge.slot;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _heading.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0.15);
    });
  }

  Future<void> _chooseWeek(ChallengeGuide guide) async {
    final number = await pickGuideWeek(context, guide, _page + 1);
    if (!mounted || number == null) return;
    setState(() => _page = number - 1);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(challengeGuideProvider);
    final colors = FsColors.of(context);
    final text = FsText.body.copyWith(color: colors.text);

    return FractionallySizedBox(
      heightFactor: 0.96,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: ValueKey<int>(_page),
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
              FsPageBar(onBack: () => Navigator.of(context).pop()),
              const SizedBox(height: 12),
              const FsSectionHead(title: 'Weekly challenges'),
              const SizedBox(height: 8),
              if (state.isLoading)
                Text('Opening the guide…', style: text)
              else if (state.hasError) ...[
                Text('The guide could not be opened.', style: text),
                const SizedBox(height: 12),
                FsButton.ghost(
                  label: 'Try again',
                  onPressed: () => ref.invalidate(challengeGuideProvider),
                ),
              ] else if (state.value case final guide?) ...[
                Text(
                  'Read the challenges at your own pace. Choose a scaled option or skip a movement if needed.',
                  style: FsText.bodySmall.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  header: true,
                  child: FsLabelCaps(
                    'Week ${_page + 1} of ${guide.weeks.length}  ·  ${guide.weeks[_page].seasonName}',
                    color: colors.accent,
                  ),
                ),
                const SizedBox(height: 8),
                FsButton.ghost(
                  key: const ValueKey<String>('fs-choose-week'),
                  label: 'Choose a week',
                  onPressed: () => _chooseWeek(guide),
                ),
                const SizedBox(height: 8),
                FsButton.ghost(
                  key: const ValueKey('fs-find-challenge'),
                  label: 'Find a challenge',
                  onPressed: () => _find(guide),
                ),
                for (final challenge in guide.weeks[_page].challenges) ...[
                  const SizedBox(height: 16),
                  _ChallengeCard(
                    challenge,
                    week: _page + 1,
                    anchor: challenge.slot == _selectedSlot ? _heading : null,
                  ),
                ],
                const SizedBox(height: 16),
                if (_page + 1 < guide.weeks.length)
                  FsButton(
                    label: 'Next week',
                    onPressed: () => setState(() => _page++),
                  ),
                if (_page > 0) ...[
                  const SizedBox(height: 10),
                  FsButton.ghost(
                    label: 'Previous week',
                    onPressed: () => setState(() => _page--),
                  ),
                ],
                const SizedBox(height: 10),
                FsButton.ghost(
                  label: 'Back to Train',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard(this.challenge, {required this.week, this.anchor});
  final int week;
  final GlobalKey? anchor;

  final GuideChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final body = FsText.body.copyWith(color: colors.text);
    final detail = FsText.bodySmall.copyWith(color: colors.textMuted);
    final slot = switch (challenge.slot) {
      'family' => 'Family',
      'iron' => 'Iron',
      'endure' => 'Endure',
      _ => throw StateError('Invalid challenge slot'),
    };

    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FsLabelCaps(
            challenge.unit == 'done'
                ? slot
                : '$slot  ·  ${challenge.target} ${challenge.unit}',
            color: colors.accent,
          ),
          const SizedBox(height: 4),
          KeyedSubtree(
            key: ValueKey('fs-guide-detail-$week-${challenge.slot}'),
            child: KeyedSubtree(
              key: anchor,
              child: FsSectionHead(title: challenge.name),
            ),
          ),
          const SizedBox(height: 10),
          Text(challenge.description, style: body),
          if (challenge.equipment != 'None') ...[
            const SizedBox(height: 8),
            Text('Equipment · ${challenge.equipment}', style: detail),
          ],
          if (challenge.scripture case final reference?) ...[
            const SizedBox(height: 8),
            Text(reference, style: detail),
          ],
          if (challenge.scaleDown case final scaled?) ...[
            const SizedBox(height: 14),
            const FsLabelCaps('Scaled'),
            const SizedBox(height: 4),
            Text(scaled, style: body),
          ],
          if (challenge.alternate case final alternate?) ...[
            const SizedBox(height: 14),
            const FsLabelCaps('Alternate'),
            const SizedBox(height: 4),
            Text(alternate, style: body),
          ],
        ],
      ),
    );
  }
}
