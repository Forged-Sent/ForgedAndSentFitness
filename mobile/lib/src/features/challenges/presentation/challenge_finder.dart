import 'package:flutter/material.dart';

import '../../../design/fs_colors.dart';
import '../../../design/fs_typography.dart';
import '../domain/challenge_guide.dart';
import '../domain/challenge_index.dart';

/// The caller receives only a selection from the built-in guide.
Future<ChallengeHit?> findChallenge(
  BuildContext context,
  ChallengeGuide guide,
) => showDialog<ChallengeHit>(
  context: context,
  useSafeArea: false,
  builder: (_) => _ChallengeFinder(guide: guide),
);

class _ChallengeFinder extends StatefulWidget {
  const _ChallengeFinder({required this.guide});
  final ChallengeGuide guide;
  @override
  State<_ChallengeFinder> createState() => _ChallengeFinderState();
}

class _ChallengeFinderState extends State<_ChallengeFinder> {
  late final _index = ChallengeIndex(widget.guide);
  final _ctl = TextEditingController();
  final _focus = FocusNode();
  final _results = ScrollController();
  List<ChallengeHit> _hits = const [];

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    _results.dispose();
    super.dispose();
  }

  void _update(String query) {
    if (_results.hasClients) _results.jumpTo(0);
    setState(() => _hits = _index.search(query));
  }

  void _clear() {
    _ctl.clear();
    _update('');
    _focus.requestFocus();
  }

  void _submit(String _) {
    if (_hits.length == 1) {
      Navigator.of(context).pop(_hits.single);
    } else {
      _focus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final count = _hits.length;
    final message = _ctl.text.trim().isEmpty
        ? 'Search by week, challenge or equipment.'
        : count == 0
        ? 'No matching challenges.'
        : count == 1
        ? '1 matching challenge'
        : '$count matching challenges';
    return Dialog.fullscreen(
      backgroundColor: colors.background,
      child: SafeArea(
        child: CustomScrollView(
          controller: _results,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            PinnedHeaderSliver(
              child: ColoredBox(
                color: colors.background,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('fs-challenge-query'),
                          controller: _ctl,
                          focusNode: _focus,
                          autofocus: true,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.search,
                          autocorrect: false,
                          enableSuggestions: false,
                          enableIMEPersonalizedLearning: false,
                          smartDashesType: SmartDashesType.disabled,
                          smartQuotesType: SmartQuotesType.disabled,
                          autofillHints: null,
                          onChanged: _update,
                          onSubmitted: _submit,
                          decoration: InputDecoration(
                            hintText: 'Find a challenge',
                            suffixIcon: _ctl.text.isEmpty
                                ? null
                                : IconButton(
                                    key: const ValueKey('fs-clear-guide-query'),
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.clear),
                                    onPressed: _clear,
                                  ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('fs-cancel-guide-query'),
                        tooltip: 'Cancel search',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    message,
                    style: FsText.body.copyWith(color: colors.textMuted),
                  ),
                ),
              ),
            ),
            SliverList.builder(
              itemCount: count,
              itemBuilder: (context, i) {
                final hit = _hits[i];
                final c = hit.challenge;
                final slot = '${c.slot[0].toUpperCase()}${c.slot.substring(1)}';
                return ListTile(
                  key: ValueKey('fs-guide-hit-${hit.week}-${c.slot}'),
                  minTileHeight: 56,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: Text(
                    c.name,
                    style: FsText.sectionTitle.copyWith(color: colors.text),
                  ),
                  subtitle: Text(
                    'Week ${hit.week} · $slot',
                    style: FsText.bodySmall.copyWith(color: colors.highlight),
                  ),
                  onTap: () => Navigator.of(context).pop(hit),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
