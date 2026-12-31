import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart';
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

enum _JournalView {
  entries('Entries', journalEmptyText),
  prayingFor(
    'Praying for',
    'No prayers here yet. Add the Prayer tag to an entry.',
  ),
  answered('Answered', 'No prayers marked answered yet.');

  const _JournalView(this.label, this.emptyMessage);

  final String label;
  final String emptyMessage;
}

/// "My journal": his entries, including the two views for his prayers.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({
    super.key,
    required this.onBack,
    required this.onNewEntry,
    required this.onOpenEntry,
  });

  /// Where Back goes. Null on the Walk tab, where this is the tab's first
  /// page and there is no Back to show.
  final VoidCallback? onBack;
  final VoidCallback onNewEntry;
  final ValueChanged<String> onOpenEntry;

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  _JournalView _view = _JournalView.entries;
  bool _reviewing = false;
  LocalStore? _store;
  _PrayerUpdate? _pending;
  bool get _prayerBusy => _pending != null;
  _PrayerUpdate? _retry;
  _PrayerUpdate? _undo;
  String? _message;

  void _setPrayerStatus(LocalStore source, JournalEntry entry) {
    if (!_canAct() ||
        !identical(source, _store) ||
        entry.ownerId != _store!.ownerId ||
        _retry?.change.entryId == entry.id) {
      return;
    }
    final last = _undo?.change;
    if (last?.entryId == entry.id && last?.baseRevision == entry.revision) {
      return;
    }
    final answeredOn = entry.isAnswered
        ? null
        : LocalDate.of(ref.read(clockProvider).now());
    final change = ref
        .read(journalActionsProvider)
        .prayerChange(
          entryId: entry.id,
          revision: entry.revision,
          answeredOn: answeredOn,
        );
    _apply(_PrayerUpdate(change, entry.answeredOn));
  }

  bool _canAct() =>
      mounted &&
      !_prayerBusy &&
      identical(_store, ref.read(localStoreProvider));

  void _undoUpdate(_PrayerUpdate update) {
    if (!_canAct() || !identical(_undo, update)) return;
    final change = update.change;
    final inverse = ref
        .read(journalActionsProvider)
        .prayerChange(
          entryId: change.entryId,
          revision: change.baseRevision! + 1,
          answeredOn: update.previousDate,
        );
    _apply(_PrayerUpdate(inverse, change.answeredOn, isUndo: true));
  }

  Future<void> _apply(_PrayerUpdate update) async {
    if (!_canAct()) return;
    final store = _store;
    setState(() {
      _pending = update;
      _message = 'Updating prayer…';
      _retry = null;
      _undo = null;
    });
    final change = update.change;
    final actions = ref.read(journalActionsProvider);
    final result = await actions.applyPrayerChange(change);
    if (!mounted ||
        !identical(_pending, update) ||
        !identical(store, ref.read(localStoreProvider))) {
      return;
    }
    setState(() {
      _pending = null;
      switch (result) {
        case EntrySave.saved:
          _message = change.answeredOn == null
              ? 'Prayer moved to Praying for.'
              : 'Prayer moved to Answered.';
          // Undo uses the revision this event produced, even when a retry
          // learns about an earlier commit after someone else edited it.
          if (!update.isUndo) _undo = update;
        case EntrySave.failed:
          _message = 'Could not confirm the prayer update. Try again.';
          _retry = update;
        case EntrySave.separate:
          _message =
              'This entry has changed or was removed. Check your journal.';
      }
    });
  }

  void _setReviewing(LocalStore store, bool reviewing) {
    if (!mounted || !identical(store, ref.read(localStoreProvider))) return;
    setState(() => _reviewing = reviewing);
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(localStoreProvider);
    if (!identical(_store, store)) {
      _store = store;
      _view = _JournalView.entries;
      _reviewing = false;
      _pending = null;
      _retry = _undo = null;
      _message = null;
    }
    final colors = FsColors.of(context);
    if (_reviewing) {
      return _JournalTextReview(
        key: ObjectKey(store),
        store: store,
        onClose: () => _setReviewing(store, false),
      );
    }
    final entries = ref.watch(journalEntriesProvider);
    final durable = ref.watch(journalDurableProvider);
    final today = ref.watch(todayDateProvider);
    // While the new read is pending Riverpod can retain the previous
    // store's entries or read error, even when both stores use the same ID.
    final failed = entries.hasError && !entries.isLoading;
    final owned = entries.hasError || entries.isLoading
        ? null
        : entries.value?.where((entry) => entry.ownerId == store.ownerId);
    final list = owned == null
        ? null
        : switch (_view) {
            _JournalView.entries => owned.toList(),
            _JournalView.prayingFor => JournalPrayers.prayingFor(owned),
            _JournalView.answered => JournalPrayers.answered(owned),
          };
    final retry = _retry;
    final undo = _undo;

    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        if (widget.onBack != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FsSpacing.page,
              20,
              FsSpacing.page,
              2,
            ),
            child: FsPageBar(onBack: widget.onBack!, trailing: 'Write it down'),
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
              Align(
                alignment: Alignment.centerLeft,
                child: FsButton.ghost(
                  key: const ValueKey<String>('fs-journal-new'),
                  label: 'New entry',
                  semanticLabel: 'New journal entry',
                  onPressed: widget.onNewEntry,
                ),
              ),
              if (!durable) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  journalNotSavedNotice,
                  style: FsText.bodySmall.copyWith(color: colors.danger),
                ),
              ],
              const SizedBox(height: FsSpacing.heroGap),
              Wrap(
                spacing: FsSpacing.heroGap,
                children: <Widget>[
                  for (final view in _JournalView.values)
                    ChoiceChip(
                      label: Text(view.label),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      selected: _view == view,
                      onSelected: (_) => setState(() => _view = view),
                    ),
                ],
              ),
              if (_message case final message?) ...<Widget>[
                const SizedBox(height: FsSpacing.heroGap),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: FsText.bodySmall.copyWith(
                      color: retry != null ? colors.danger : colors.text,
                    ),
                  ),
                ),
                if (retry != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FsButton.ghost(
                      label: 'Retry prayer update',
                      onPressed: () {
                        if (identical(_retry, retry)) _apply(retry);
                      },
                    ),
                  ),
                if (undo != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FsButton.ghost(
                      label: 'Undo',
                      semanticLabel: 'Undo prayer update',
                      onPressed: () => _undoUpdate(undo),
                    ),
                  ),
              ],
              const SizedBox(height: FsSpacing.heroGap),
              if (list == null)
                Text(
                  failed
                      ? 'Your journal could not be read.'
                      : 'Loading your journal…',
                  key: const ValueKey<String>('fs-journal-state'),
                  style: FsText.body.copyWith(color: colors.text),
                )
              else if (list.isEmpty)
                Text(
                  _view.emptyMessage,
                  key: const ValueKey<String>('fs-journal-empty'),
                  style: FsText.body.copyWith(color: colors.textMuted),
                )
              else
                for (final entry in list)
                  _EntryRow(
                    entry: entry,
                    when: journalWhen(entry, today),
                    onOpen: () {
                      if (mounted &&
                          identical(store, ref.read(localStoreProvider))) {
                        widget.onOpenEntry(entry.id);
                      }
                    },
                    onUpdatePrayer:
                        !_prayerBusy &&
                            (retry == null || retry.change.entryId != entry.id)
                        ? () => _setPrayerStatus(store, entry)
                        : null,
                  ),
              if (list == null && failed) ...<Widget>[
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FsButton.ghost(
                    label: 'Try again',
                    onPressed: () {
                      if (!mounted ||
                          !identical(store, ref.read(localStoreProvider)))
                        return;
                      final current = ref.read(journalEntriesProvider);
                      if (current.hasError && !current.isLoading) {
                        ref.invalidate(journalEntriesProvider);
                      }
                    },
                  ),
                ),
              ],
              const SizedBox(height: FsSpacing.block),
              Align(
                alignment: Alignment.centerLeft,
                child: FsButton.ghost(
                  key: const ValueKey<String>('fs-journal-review-text'),
                  label: 'Review journal text',
                  onPressed: () => _setReviewing(store, true),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A fresh subscription for the active store, with no copied file or handoff.
class _JournalTextReview extends StatefulWidget {
  const _JournalTextReview({
    super.key,
    required this.store,
    required this.onClose,
  });

  final LocalStore store;
  final VoidCallback onClose;

  @override
  State<_JournalTextReview> createState() => _JournalTextReviewState();
}

class _JournalTextReviewState extends State<_JournalTextReview> {
  late Stream<List<JournalEntry>> _entries = widget.store.journal.watchEntries(
    widget.store.ownerId,
  );
  int _generation = 0;

  void _retry() => setState(() {
    _generation++;
    _entries = widget.store.journal.watchEntries(widget.store.ownerId);
  });

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onClose();
      },
      child: StreamBuilder<List<JournalEntry>>(
        key: ValueKey(_generation),
        stream: _entries,
        builder: (context, snapshot) {
          final failed =
              snapshot.hasError ||
              snapshot.connectionState == ConnectionState.done;
          final loading =
              snapshot.connectionState == ConnectionState.waiting ||
              !snapshot.hasData;
          final entries = failed || loading
              ? <JournalEntry>[]
              : (snapshot.data!
                    .where((entry) => entry.ownerId == widget.store.ownerId)
                    .toList()
                  ..sort((a, b) {
                    final time = a.createdAtUtc.compareTo(b.createdAtUtc);
                    return time != 0 ? time : a.id.compareTo(b.id);
                  }));
          return CustomScrollView(
            key: const ValueKey<String>('fs-journal-text-review'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(FsSpacing.page),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FsPageBar(
                        onBack: widget.onClose,
                        trailing: 'Journal text',
                      ),
                      const SizedBox(height: FsSpacing.block),
                      Semantics(
                        header: true,
                        child: Text(
                          'Private journal review',
                          style: FsText.sectionTitle.copyWith(
                            color: colors.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This is a private on-device review. A text file would be unprotected.',
                        style: FsText.bodySmall.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: FsSpacing.block),
                      if (!widget.store.journal.durable)
                        Text(
                          journalNotSavedNotice,
                          style: FsText.bodySmall.copyWith(
                            color: colors.danger,
                          ),
                        ),
                      if (failed) ...[
                        const Text('Could not load journal text.'),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FsButton.ghost(
                            label: 'Try again',
                            onPressed: _retry,
                          ),
                        ),
                      ] else if (loading)
                        const Text('Loading journal text…')
                      else if (entries.isEmpty)
                        const Text('No saved entries yet.'),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: FsSpacing.page),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final entry = entries[index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${shortDate(entry.day)}, ${entry.day.year} · ${clockTime(entry.createdAtLocal)}',
                          style: FsText.heroSubtitle.copyWith(
                            color: colors.highlight,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (entry.prompt.isNotEmpty) ...[
                          Text(
                            entry.prompt,
                            style: FsText.bodySmall.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (entry.tags.isNotEmpty)
                          Text(
                            'Tags: ${entry.tags.map((tag) => tag.label).join(', ')}',
                            style: FsText.bodySmall.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        Text(
                          entry.text,
                          style: FsText.body.copyWith(color: colors.text),
                        ),
                        if (index + 1 < entries.length)
                          Divider(
                            height: FsSpacing.block * 1.5,
                            color: colors.hairline,
                          ),
                      ],
                    );
                  }, childCount: entries.length),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(FsSpacing.page),
                  child: FsButton.ghost(
                    label: 'Close',
                    onPressed: widget.onClose,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The original operation and date needed to retry it or reverse it.
class _PrayerUpdate {
  const _PrayerUpdate(this.change, this.previousDate, {this.isUndo = false});

  final JournalChange change;
  final LocalDate? previousDate;
  final bool isUndo;
}

/// One entry in the list: when it was written, then how it starts.
class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.when,
    required this.onOpen,
    required this.onUpdatePrayer,
  });

  final JournalEntry entry;
  final String when;
  final VoidCallback onOpen;
  final VoidCallback? onUpdatePrayer;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final preview = journalPreview(entry.text);

    final answeredOn = entry.answeredOn;
    final answeredDate = answeredOn == null
        ? null
        : 'Answered ${shortDate(answeredOn)}, ${answeredOn.year}';
    final tags = entry.tags.map((tag) => tag.label).toList();

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            button: true,
            label: <String>[
              'Open entry from $when',
              preview,
              if (tags.isNotEmpty) 'Tags: ${tags.join(', ')}',
              if (answeredDate != null) answeredDate,
            ].join('. '),
            excludeSemantics: true,
            onTap: onOpen,
            child: InkWell(
              key: ValueKey<String>('fs-journal-entry-${entry.id}'),
              onTap: onOpen,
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
                    Text(
                      preview,
                      style: FsText.body.copyWith(color: colors.text),
                    ),
                    if (tags.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        tags.join(' · '),
                        style: FsText.bodySmall.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                    if (answeredDate != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        answeredDate,
                        style: FsText.bodySmall.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (entry.isPrayer)
            Padding(
              padding: const EdgeInsets.only(bottom: FsSpacing.heroGap),
              child: FsButton.ghost(
                key: ValueKey<String>('fs-journal-prayer-${entry.id}'),
                label: entry.isAnswered ? 'Reopen' : 'Mark answered',
                semanticLabel: entry.isAnswered
                    ? 'Reopen prayer'
                    : 'Mark prayer answered',
                onPressed: onUpdatePrayer,
              ),
            ),
        ],
      ),
    );
  }
}
