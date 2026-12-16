import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart';
import '../domain/on_this_day.dart';
import '../domain/self_check.dart';
import 'journal_view_model.dart';

/// How many characters of an entry the list shows before "…". The
/// prototype's 220.
const int journalPreviewLength = 220;

/// What the list shows of [text]: all of it, or its start and "…".
///
/// Counted and cut in whole characters as he sees them, so an emoji or an
/// accented letter at the cut is never split in two. For plain text this is
/// the same place the prototype cuts.
String journalPreview(String text) {
  final characters = text.characters;
  return characters.length > journalPreviewLength
      ? '${characters.take(journalPreviewLength)}…'
      : text;
}

/// What the Journal page says when there is nothing in it.
const String journalEmptyText =
    'Nothing written yet. Write under today’s reading, or tap New entry '
    'and write about your workout, your day, your family or your faith.';

/// "My journal": his entries, newest first. Tapping one opens it.
///
/// The prototype's `drawJournalPage`, without its prayer tabs, tags and
/// search, which prompt P06 leaves for later.
class JournalPage extends ConsumerWidget {
  const JournalPage({
    super.key,
    required this.onBack,
    required this.onNewEntry,
    required this.onOpenEntry,
    required this.onSelfCheck,
  });

  /// Where Back goes. Null on the Walk tab, where this is the tab's first
  /// page and there is no Back to show.
  final VoidCallback? onBack;
  final VoidCallback onNewEntry;
  final ValueChanged<String> onOpenEntry;

  /// Opens the Sabbath self-check.
  final VoidCallback onSelfCheck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FsColors.of(context);
    final entries = ref.watch(journalEntriesProvider);
    final durable = ref.watch(journalDurableProvider);
    final today = ref.watch(todayDateProvider);
    final list = entries.value;
    final back = list == null ? null : onThisDay(list, today);

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        if (onBack != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FsSpacing.page,
              20,
              FsSpacing.page,
              2,
            ),
            child: FsPageBar(onBack: onBack!, trailing: 'Write it down'),
          ),
        const FsHeroHeader(kicker: 'Only you can read it', title: 'My journal'),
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
              if (list != null && ref.watch(sabbathTodayProvider)) ...<Widget>[
                _SelfCheckCard(
                  done: SelfCheck.doneOn(list, today),
                  durable: durable,
                  onStart: onSelfCheck,
                ),
                const SizedBox(height: 14),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: FsButton.ghost(
                  key: const ValueKey<String>('fs-journal-new'),
                  label: 'New entry',
                  semanticLabel: 'New journal entry',
                  onPressed: onNewEntry,
                ),
              ),
              if (!durable) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  journalNotSavedNotice,
                  style: FsText.bodySmall.copyWith(color: colors.danger),
                ),
              ],
              if (back != null) ...<Widget>[
                const SizedBox(height: 14),
                _OnThisDayCard(
                  back: back,
                  onRead: () => onOpenEntry(back.entry.id),
                ),
              ],
              const SizedBox(height: 10),
              if (list == null)
                Text(
                  entries.hasError
                      ? 'Your journal could not be read.'
                      : 'Loading your journal…',
                  key: const ValueKey<String>('fs-journal-state'),
                  style: FsText.body.copyWith(color: colors.text),
                )
              else if (list.isEmpty)
                Text(
                  journalEmptyText,
                  key: const ValueKey<String>('fs-journal-empty'),
                  style: FsText.body.copyWith(color: colors.textMuted),
                )
              else
                for (final entry in list)
                  _EntryRow(
                    entry: entry,
                    when: journalWhen(entry, today),
                    onOpen: () => onOpenEntry(entry.id),
                  ),
              if (list == null && entries.hasError) ...<Widget>[
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FsButton.ghost(
                    label: 'Try again',
                    onPressed: () => ref.invalidate(journalEntriesProvider),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "On this day, one year ago, Nov 10, 2025", and "Read it". It shows none
/// of his words, drawn or to a screen reader: an old entry can be a hard
/// one, and someone may be looking at his screen. The tap is his choice.
class _OnThisDayCard extends StatelessWidget {
  const _OnThisDayCard({required this.back, required this.onRead});

  final OnThisDay back;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final when = shortDateWithYear(back.entry.day);
    return FsCard(
      key: const ValueKey<String>('fs-journal-on-this-day'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            container: true,
            child: Text(
              'On this day, ${back.ago}, $when',
              style: FsText.body.copyWith(color: colors.text),
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            container: true,
            child: FsButton.mini(
              key: const ValueKey<String>('fs-journal-on-this-day-read'),
              label: 'Read it',
              semanticLabel: 'Read what you wrote on $when',
              onPressed: onRead,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Be watchful", at the top of the Journal page on his Sabbath: it opens
/// the self-check, or says that today's is done.
class _SelfCheckCard extends StatelessWidget {
  const _SelfCheckCard({
    required this.done,
    required this.durable,
    required this.onStart,
  });

  final bool done;
  final bool durable;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return FsCard(
      key: const ValueKey<String>('fs-self-check-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: 'Be watchful'),
          const SizedBox(height: 8),
          // Always in the tree, so a screen reader announces that it is done.
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              !done
                  ? 'Three honest questions about your week. Only you can read '
                        'your answers.'
                  : durable
                  ? 'Done today. Saved to your journal.'
                  : 'Done today. It is not kept when the app closes.',
              key: const ValueKey<String>('fs-self-check-state'),
              style: FsText.body.copyWith(color: colors.text),
            ),
          ),
          if (!done) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                container: true,
                child: FsButton.mini(
                  key: const ValueKey<String>('fs-self-check-start'),
                  label: 'Start',
                  semanticLabel: 'Start the Sabbath self-check',
                  onPressed: onStart,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One entry in the list: when it was written, then how it starts.
class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.when,
    required this.onOpen,
  });

  final JournalEntry entry;
  final String when;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final preview = journalPreview(entry.text);

    return Semantics(
      button: true,
      label: 'Open entry from $when. $preview',
      excludeSemantics: true,
      onTap: onOpen,
      child: InkWell(
        key: ValueKey<String>('fs-journal-entry-${entry.id}'),
        onTap: onOpen,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                FsLabelCaps(
                  when,
                  style: FsText.kicker,
                  color: colors.highlight,
                ),
                const SizedBox(height: 4),
                Text(preview, style: FsText.body.copyWith(color: colors.text)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
