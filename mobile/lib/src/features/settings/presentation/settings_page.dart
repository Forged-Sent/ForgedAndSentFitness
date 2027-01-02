import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../devotional/domain/devotional.dart';
import '../../help/presentation/help_section_anchor.dart';
import '../application/preview_points_provider.dart';
import 'appearance_card.dart';

/// What Settings says when a change to a setting could not be saved. The
/// reading says the same when Amen could not be saved.
const String settingNotSavedNotice = 'That did not save. Try again.';

/// Settings, as far as build step S1 needs them: the switch that shows
/// preview point values (decision Q5), light or dark, the scripture credits,
/// and the way to the developer's build status page.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({
    super.key,
    required this.onBack,
    required this.onOpenStatus,
    required this.onOpenJournal,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenStatus;

  /// Opens his private journal.
  final VoidCallback onOpenJournal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FsColors.of(context);
    final store = ref.watch(localStoreProvider);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);

    // One list child, so every help section is laid out and can be revealed
    // even when large text puts it far below a short screen.
    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                20,
                FsSpacing.page,
                2,
              ),
              child: FsPageBar(onBack: onBack),
            ),
            const FsHeroHeader(
              kicker: 'This phone',
              title: 'Settings',
              actions: <FsHeroAction>[
                FsHeroAction(
                  FsHeroActionKind.search,
                  label: 'Search how the app works',
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                FsSpacing.block,
                FsSpacing.page,
                FsSpacing.pageBottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _HelpMark(
                    section: HelpSection.appearance,
                    child: AppearanceCard(),
                  ),
                  const SizedBox(height: FsSpacing.block),
                  _HelpMark(
                    section: HelpSection.previewPoints,
                    child: _PreviewPointsCard(
                      key: ObjectKey(store),
                      store: store,
                    ),
                  ),
                  const SizedBox(height: FsSpacing.block),
                  FsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const FsSectionHead(title: 'My journal'),
                        const SizedBox(height: 6),
                        Text(
                          'Private. It is not sent to any server, and it is never scored.',
                          style: note,
                        ),
                        const SizedBox(height: 10),
                        FsButton.ghost(
                          key: const ValueKey<String>('fs-settings-journal'),
                          label: 'Open my journal',
                          onPressed: onOpenJournal,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FsSpacing.block),
                  FsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const FsSectionHead(title: 'Scripture'),
                        const SizedBox(height: 6),
                        Text(ScriptureNotices.bsb, style: note),
                        const SizedBox(height: 6),
                        Text(ScriptureNotices.esv, style: note),
                      ],
                    ),
                  ),
                  const SizedBox(height: FsSpacing.block),
                  FsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const FsSectionHead(title: 'This build'),
                        const SizedBox(height: 10),
                        FsButton.ghost(
                          label: 'Build status',
                          onPressed: onOpenStatus,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Marks a section a Help answer can reveal.
///
/// Each instance has its own key and registers it as the current one. A
/// Settings page still animating out can then share the screen with a new one
/// without two widgets holding the same GlobalKey.
class _HelpMark extends ConsumerStatefulWidget {
  const _HelpMark({required this.section, required this.child});

  final HelpSection section;
  final Widget child;

  @override
  ConsumerState<_HelpMark> createState() => _HelpMarkState();
}

class _HelpMarkState extends ConsumerState<_HelpMark> {
  final GlobalKey _key = GlobalKey();

  @override
  void initState() {
    super.initState();
    ref.read(helpSectionKeysProvider)[widget.section] = _key;
  }

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: _key, child: widget.child);
}

class _PreviewPointsCard extends ConsumerStatefulWidget {
  const _PreviewPointsCard({super.key, required this.store});

  final LocalStore store;

  @override
  ConsumerState<_PreviewPointsCard> createState() => _PreviewPointsCardState();
}

class _PreviewPointsCardState extends ConsumerState<_PreviewPointsCard> {
  /// True while a change to the switch is on its way to the store.
  bool _saving = false;

  /// True once a change to the switch could not be saved, until one is. It
  /// stays true while he tries again: the line goes only when the store has
  /// the change.
  bool _saveFailed = false;

  bool get _active =>
      mounted && identical(widget.store, ref.read(localStoreProvider));

  void _retry() {
    if (!_active) return;
    final provider = previewPointsProvider(widget.store);
    final current = ref.read(provider);
    if (current.isLoading || current.hasError || !current.hasValue) {
      ref.invalidate(provider);
    }
  }

  /// Asks the store to turn the preview point values on or off.
  ///
  /// The switch itself is never moved here. It shows what the store holds,
  /// so it moves when the store has the change, and stays where it is when
  /// the store refuses it; the page then says so.
  Future<void> _setShowPoints(bool show) async {
    if (!_active || _saving) return;
    final current = ref.read(previewPointsProvider(widget.store));
    if (current.isLoading ||
        current.hasError ||
        !current.hasValue ||
        current.value == show) {
      return;
    }
    setState(() => _saving = true);
    var saved = true;
    try {
      await widget.store.settings.setShowPreviewPoints(show);
    } catch (_) {
      saved = false;
    }
    if (!_active) return;
    setState(() {
      _saving = false;
      _saveFailed = !saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);
    final provider = previewPointsProvider(widget.store);
    final preference = ref.watch(provider);
    final showPoints = preference.isLoading || preference.hasError
        ? null
        : preference.value;
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Points'),
          const SizedBox(height: 4),
          if (showPoints == null) ...[
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                preference.hasError && !preference.isLoading
                    ? 'Point preference could not be loaded.'
                    : 'Loading point preference…',
                style: note,
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FsButton.ghost(
                key: const ValueKey<String>('fs-preview-points-retry'),
                label: 'Try again',
                semanticLabel: 'Try again to load point preference',
                onPressed: _retry,
              ),
            ),
          ] else
            MergeSemantics(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Show point values',
                      style: FsText.body.copyWith(color: colors.text),
                    ),
                  ),
                  Switch(
                    key: const ValueKey<String>('fs-preview-points'),
                    value: showPoints,
                    activeThumbColor: colors.onAccent,
                    activeTrackColor: colors.accent,
                    // Not offered while a change is on its way:
                    // a second tap would be ignored, so the switch
                    // says that it is not available.
                    onChanged: _saving ? null : _setShowPoints,
                  ),
                ],
              ),
            ),
          if (_saveFailed) ...<Widget>[
            Semantics(
              // A node of its own, so a screen reader announces
              // this line when it appears and nothing else.
              container: true,
              liveRegion: true,
              child: Text(
                settingNotSavedNotice,
                key: const ValueKey<String>('fs-preview-points-not-saved'),
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            'Preview, not official. These are the prototype’s '
            'values. The app does not score anything yet.',
            style: note,
          ),
        ],
      ),
    );
  }
}
