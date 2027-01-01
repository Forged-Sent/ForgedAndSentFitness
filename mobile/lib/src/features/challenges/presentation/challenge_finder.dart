import 'package:flutter/material.dart';

import '../../../design/fs_colors.dart';
import '../../../design/fs_typography.dart';
import '../domain/challenge_guide.dart';
import '../domain/challenge_index.dart';
import 'challenge_filters.dart';

/// The caller receives only a selection from the built-in guide.
Future<ChallengeHit?> findChallenge(
  BuildContext context,
  ChallengeGuide guide,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<ChallengeHit>(
    context: context,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    useSafeArea: false,
    builder: (_) => _ChallengeFinder(guide: guide),
  );
  final selection = await navigator.push(route);
  // A fading dialog still blocks the guide's accessibility tree.
  await route.completed;
  return selection;
}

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
  String? _type;
  String? _gear;

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    _results.dispose();
    super.dispose();
  }

  // A filter dialog can cover the finder while a submission from its
  // keyboard or a tap on a previous result is still being delivered.
  bool get _current => mounted && ModalRoute.of(context)?.isCurrent == true;

  void _cancel() {
    if (_current) Navigator.of(context).pop();
  }

  void _choose(ChallengeHit hit) {
    if (_current && _hits.contains(hit)) Navigator.of(context).pop(hit);
  }

  void _update(String query) {
    if (!_current || query != _ctl.text) return;
    if (_results.hasClients) _results.jumpTo(0);
    setState(
      () => _hits = _index.search(
        query,
        slot: _type?.toLowerCase(),
        equipment: _gear,
      ),
    );
  }

  void _filter(String? type, String? gear) {
    if (!_current) return;
    _type = type;
    _gear = gear;
    _update(_ctl.text);
  }

  void _clear() {
    if (!_current) return;
    _ctl.clear();
    _update('');
    _focus.requestFocus();
  }

  void _submit(String value) {
    if (!_current || value != _ctl.text) return;
    if (_hits.length == 1) {
      _choose(_hits.single);
    } else {
      _focus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final count = _hits.length;
    final message = _ctl.text.trim().isEmpty && _type == null && _gear == null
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
                      IconButton(
                        key: const ValueKey('fs-cancel-guide-query'),
                        tooltip: 'Cancel search',
                        onPressed: _cancel,
                        icon: const BackButtonIcon(),
                      ),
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
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChallengeFilters(
                    type: _type,
                    gear: _gear,
                    equipment: _index.equipment,
                    onChanged: _filter,
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        message,
                        style: FsText.body.copyWith(color: colors.textMuted),
                      ),
                    ),
                  ),
                  // Keep a unique match with the header so it remains a
                  // keyboard and accessibility target on small displays.
                  if (count == 1) _result(context, 0),
                ],
              ),
            ),
            if (count > 1)
              SliverList.builder(itemCount: count, itemBuilder: _result),
          ],
        ),
      ),
    );
  }

  Widget _result(BuildContext context, int i) {
    final colors = FsColors.of(context);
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
      onTap: () => _choose(hit),
    );
  }
}
