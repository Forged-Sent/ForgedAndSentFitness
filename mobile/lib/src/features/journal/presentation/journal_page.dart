import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart';
import '../domain/on_this_day.dart';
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

final _journalChangesProvider = StreamProvider.autoDispose
    .family<int, LocalStore>(
      (ref, store) => store.journal.watchGeneration(store.ownerId),
    );

/// "My journal": his entries, including the two views for his prayers.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({
    super.key,
    required this.onBack,
    required this.onNewEntry,
    required this.onOpenEntry,
    this.onSelfCheck,
  });

  /// Where Back goes. Null on the Walk tab, where this is the tab's first
  /// page and there is no Back to show.
  final VoidCallback? onBack;
  final VoidCallback onNewEntry;
  final ValueChanged<String> onOpenEntry;
  final VoidCallback? onSelfCheck;

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  _JournalView _view = _JournalView.entries;
  Object? _readingSelfCheck;
  String? _selectedSelfCheckId;
  bool _selfCheckReadFailed = false;
  LocalStore? _store;
  JournalTag? _tagFilter;
  // A live reorder must not transfer keyboard focus to a different tag.
  final _tagChipKeys = <JournalTag, UniqueKey>{};
  _PrayerUpdate? _pending;
  bool get _prayerBusy => _pending != null;
  _PrayerUpdate? _retry;
  _PrayerUpdate? _undo;
  Object? _openingPrayer;
  String? _message;
  (LocalDate, String, int)? _anniversaryKey;
  Object? _openingAnniversary;
  String? _anniversaryMessage;
  final _unverifiedRows = <String, int>{};
  final _rowRetries = <(String, int), Object>{};
  (LocalDate, _JournalView, JournalTag?)? _verificationView;
  final _statusKey = GlobalKey();
  Object? _resultMarker;

  Iterable<JournalEntry>? _currentSelfChecks(LocalStore store, LocalDate day) {
    if (!mounted ||
        !identical(store, ref.read(localStoreProvider)) ||
        _view != _JournalView.entries ||
        !_journalIsVisible ||
        LocalDate.of(ref.read(clockProvider).now()) != day ||
        !ref.read(sabbathOnProvider(day))) {
      return null;
    }
    final entries = ref.read(journalEntriesProvider);
    if (entries.isLoading || entries.hasError) return null;
    return entries.value?.where(
      (entry) =>
          entry.ownerId == store.ownerId &&
          entry.day == day &&
          entry.source == JournalSource.watch,
    );
  }

  void _startSelfCheck(LocalStore store, LocalDate day) {
    if (_currentSelfChecks(store, day)?.isEmpty == true) {
      widget.onSelfCheck?.call();
    }
  }

  Future<void> _readSelfCheck(
    LocalStore store,
    LocalDate day,
    String id,
  ) async {
    bool current() => _currentSelfChecks(store, day)?.firstOrNull?.id == id;

    if (_readingSelfCheck != null || !current()) return;
    final request = Object();
    setState(() {
      _readingSelfCheck = request;
      _selfCheckReadFailed = false;
    });
    try {
      final entry = await store.journal.entry(store.ownerId, id);
      if (!identical(_readingSelfCheck, request) ||
          !current() ||
          entry == null ||
          entry.ownerId != store.ownerId ||
          entry.id != id ||
          entry.day != day ||
          entry.source != JournalSource.watch)
        return;
      widget.onOpenEntry(id);
    } catch (_) {
      if (identical(_readingSelfCheck, request) && current()) {
        setState(() => _selfCheckReadFailed = true);
      }
    } finally {
      if (mounted && identical(_readingSelfCheck, request)) {
        setState(() => _readingSelfCheck = null);
      }
    }
  }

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

  // A journal page can remain mounted under an entry or on another tab.
  bool get _journalIsVisible {
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) != true) {
      return false;
    }
    final shell = ModalRoute.of(Navigator.of(context).context);
    return shell == null || shell.isCurrent;
  }

  bool _watchHasMovedPrayer(_PrayerUpdate update) {
    final entries = ref.read(journalEntriesProvider);
    return !entries.isLoading &&
        !entries.hasError &&
        (entries.value?.any(update.matchesMovedPrayer) ?? false);
  }

  Future<void> _openMovedPrayer(LocalStore store, _PrayerUpdate update) async {
    if (!_canAct() ||
        !identical(_store, store) ||
        !identical(_undo, update) ||
        _openingPrayer != null ||
        !_journalIsVisible ||
        !_watchHasMovedPrayer(update)) {
      return;
    }

    // A write can commit before the list's stream delivers its next value.
    final request = Object();
    setState(() => _openingPrayer = request);
    JournalEntry? current;
    var readFailed = false;
    try {
      current = await store.journal.entry(store.ownerId, update.change.entryId);
    } catch (_) {
      readFailed = true;
    }

    if (!mounted || !identical(_openingPrayer, request)) return;
    setState(() => _openingPrayer = null);
    if (!_canAct() ||
        !identical(_store, store) ||
        !identical(_undo, update) ||
        !_journalIsVisible) {
      return;
    }
    if (readFailed) {
      setState(() => _message = 'Could not open this prayer. Try again.');
    } else if (current == null || !update.matchesMovedPrayer(current)) {
      setState(() {
        _undo = null;
        _message = _changedPrayerMessage;
      });
    } else if (_watchHasMovedPrayer(update)) {
      setState(() => _message = update.moveMessage);
      widget.onOpenEntry(current.id);
    }
  }

  /// Whether the page that showed "On this day" is still the one he is on.
  bool _canReadAnniversary(LocalStore store, LocalDate today) =>
      mounted &&
      identical(_store, store) &&
      identical(store, ref.read(localStoreProvider)) &&
      _view == _JournalView.entries &&
      _tagFilter == null &&
      today == LocalDate.of(ref.read(clockProvider).now()) &&
      _journalIsVisible;

  bool _sameVersion(JournalEntry current, JournalEntry shown) =>
      current.ownerId == shown.ownerId &&
      current.id == shown.id &&
      current.revision == shown.revision &&
      current.day == shown.day &&
      current.createdAtUtc == shown.createdAtUtc &&
      current.utcOffset == shown.utcOffset &&
      current.editedAtUtc == shown.editedAtUtc;

  bool _watchStillShows(LocalStore store, LocalDate today, OnThisDay shown) {
    final entries = ref.read(journalEntriesProvider);
    if (entries.isLoading || entries.hasError) return false;
    final live = onThisDay(
      entries.value?.where((entry) => entry.ownerId == store.ownerId) ??
          const <JournalEntry>[],
      today,
    );
    return live != null &&
        live.ago == shown.ago &&
        _sameVersion(live.entry, shown.entry);
  }

  bool _isCurrentStore(LocalStore store) =>
      mounted &&
      identical(_store, store) &&
      identical(store, ref.read(localStoreProvider));

  bool _needsVerification(JournalEntry entry) {
    final revision = _unverifiedRows[entry.id];
    return revision != null && entry.revision <= revision;
  }

  void _markUnverified(JournalEntry entry) {
    final pending = _unverifiedRows[entry.id];
    if (pending == null || pending < entry.revision) {
      _unverifiedRows[entry.id] = entry.revision;
    }
  }

  void _verifyRows(LocalStore store) {
    if (!_isCurrentStore(store) || _unverifiedRows.isEmpty) return;
    final entries = ref.read(journalEntriesProvider);
    if (entries.isLoading || entries.hasError) return;
    final generation = store.journal.generation(store.ownerId);
    for (final entry in entries.requireValue) {
      // A direct retry is already checking this exact revision.
      if (_rowRetries.containsKey((entry.id, entry.revision))) continue;
      if (entry.ownerId == store.ownerId && _needsVerification(entry)) {
        unawaited(_verifyRow(store, entry, generation));
      }
    }
  }

  Future<void> _verifyRow(
    LocalStore store,
    JournalEntry shown,
    int generation,
  ) async {
    try {
      final fresh = await store.journal.entry(store.ownerId, shown.id);
      if (_isCurrentStore(store) &&
          generation == store.journal.generation(store.ownerId) &&
          fresh != null &&
          _sameVersion(fresh, shown)) {
        _restoreRow(shown);
      }
    } catch (_) {
      // Keep the row hidden until the list updates or verification succeeds.
    }
  }

  void _restoreRow(JournalEntry entry) {
    if (_unverifiedRows[entry.id] != entry.revision) return;
    setState(() {
      _unverifiedRows.remove(entry.id);
      // Verifying the row disproves "changed or removed". It does not open
      // the entry, so a request to try again still stands.
      if (_anniversaryKey case (
        _,
        final id,
        final revision,
      ) when id == entry.id && revision == entry.revision) {
        if (_anniversaryMessage == _changedPrayerMessage) {
          _anniversaryMessage = null;
        }
      }
    });
  }

  void _cancelAnniversaryRead() {
    _openingAnniversary = null;
    _anniversaryMessage = null;
  }

  Future<void> _readAnniversary(
    LocalStore store,
    LocalDate today,
    OnThisDay shown,
  ) async {
    if (_openingAnniversary != null ||
        !_canReadAnniversary(store, today) ||
        !_watchStillShows(store, today, shown)) {
      return;
    }

    // A write can commit before the list's stream delivers its next value.
    final request = Object();
    setState(() {
      _openingAnniversary = request;
      _anniversaryMessage = null;
    });
    int generation;
    JournalEntry? current;
    bool readFailed;
    // The generation is owner-wide, so another entry's save also moves it.
    // Read once more, and only once, while this request is still on screen.
    for (var reads = 1; ; reads++) {
      generation = store.journal.generation(store.ownerId);
      readFailed = false;
      try {
        current = await store.journal.entry(store.ownerId, shown.entry.id);
      } catch (_) {
        // Nothing about the failure is logged: it could carry his words.
        readFailed = true;
      }
      if (reads == 2 ||
          !identical(_openingAnniversary, request) ||
          !_canReadAnniversary(store, today) ||
          generation == store.journal.generation(store.ownerId) ||
          // A missing or different version is already a final answer.
          (!readFailed &&
              (current == null || !_sameVersion(current, shown.entry)))) {
        break;
      }
      // The watch can still contain a deleted entry. Keep its old words
      // and actions hidden while the second direct read is pending.
      _rowRetries[(shown.entry.id, shown.entry.revision)] = request;
      setState(() => _markUnverified(shown.entry));
    }

    if (!_isCurrentStore(store)) return;
    final row = (shown.entry.id, shown.entry.revision);
    if (identical(_rowRetries[row], request)) _rowRetries.remove(row);
    final isOpening = identical(_openingAnniversary, request);
    final canNavigate = isOpening && _canReadAnniversary(store, today);
    if (isOpening) setState(() => _openingAnniversary = null);
    final changedDuringRead =
        generation != store.journal.generation(store.ownerId);
    final entry = shown.entry;
    // Only a read that answered can say the entry changed or was removed.
    final differs =
        !readFailed && (current == null || !_sameVersion(current, entry));
    if (readFailed ||
        changedDuringRead ||
        current == null ||
        !_sameVersion(current, entry)) {
      // The list may already have replaced this revision while the read ran.
      final listed = ref.read(journalEntriesProvider).value;
      if (listed != null && !listed.any((row) => _sameVersion(row, entry))) {
        return;
      }
      setState(() {
        _markUnverified(entry);
        if (canNavigate) {
          _anniversaryMessage = differs
              ? _changedPrayerMessage
              : _openRetryMessage;
        }
      });
      if (changedDuringRead && !readFailed) _verifyRows(store);
    } else {
      _restoreRow(entry);
      if (canNavigate && _watchStillShows(store, today, shown)) {
        widget.onOpenEntry(current.id);
      }
    }
  }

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
      _resultMarker = null;
      _pending = update;
      _message = 'Updating prayer…';
      _retry = null;
      _undo = null;
    });
    final actions = ref.read(journalActionsProvider);
    final result = await actions.applyPrayerChange(update.change);
    if (!mounted ||
        !identical(_pending, update) ||
        !identical(store, ref.read(localStoreProvider))) {
      return;
    }
    final marker = Object();
    setState(() {
      _resultMarker = marker;
      _pending = null;
      switch (result) {
        case EntrySave.saved:
          _message = update.moveMessage;
          // Undo uses the revision this event produced, even when a retry
          // learns about an earlier commit after someone else edited it.
          if (!update.isUndo) _undo = update;
        case EntrySave.failed:
          _message = 'Could not confirm the prayer update. Try again.';
          _retry = update;
        case EntrySave.separate:
          _message = _changedPrayerMessage;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_resultMarker, marker) ||
          !identical(store, ref.read(localStoreProvider)) ||
          !_journalIsVisible) {
        return;
      }
      final status = _statusKey.currentContext;
      if (status != null) Scrollable.ensureVisible(status);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(localStoreProvider);
    if (!identical(_store, store)) {
      _store = store;
      _readingSelfCheck = null;
      _selectedSelfCheckId = null;
      _selfCheckReadFailed = false;
      _view = _JournalView.entries;
      _tagFilter = null;
      _tagChipKeys.clear();
      _pending = null;
      _retry = _undo = null;
      _openingPrayer = null;
      _message = null;
      _resultMarker = null;
      _unverifiedRows.clear();
      _rowRetries.clear();
      _verificationView = null;
      _cancelAnniversaryRead();
    }
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) != true) {
      _readingSelfCheck = null;
      _selfCheckReadFailed = false;
    }
    final colors = FsColors.of(context);
    ref.listen(journalEntriesProvider, (_, next) {
      if (!next.isLoading && !next.hasError) _verifyRows(store);
    });
    ref.listen(_journalChangesProvider(store), (previous, next) {
      if (previous?.value != null && next.value != previous?.value) {
        _verifyRows(store);
      }
    });
    final entries = ref.watch(journalEntriesProvider);
    final durable = ref.watch(journalDurableProvider);
    final today = ref.watch(todayDateProvider);
    // While the new read is pending Riverpod can retain the previous
    // store's entries or read error, even when both stores use the same ID.
    final failed = entries.hasError && !entries.isLoading;
    final owned = entries.hasError || entries.isLoading
        ? null
        : entries.value
              ?.where((entry) => entry.ownerId == store.ownerId)
              .toList();
    if (_unverifiedRows.isNotEmpty && owned != null) {
      final pending = {
        for (final entry in owned)
          if (_needsVerification(entry)) entry.id,
      };
      _unverifiedRows.removeWhere((id, _) => !pending.contains(id));
    }
    final tags = widget.onBack == null && owned != null
        ? JournalTag.ordered(owned.expand((entry) => entry.tags))
        : const <JournalTag>{};
    if (owned != null && !tags.contains(_tagFilter)) _tagFilter = null;
    final filter = _tagFilter;
    final view = _journalIsVisible ? (today, _view, filter) : null;
    if (view != _verificationView) {
      _verificationView = view;
      if (view != null && _unverifiedRows.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _verifyRows(store));
      }
    }
    final options = [
      for (final tag in tags)
        if (tag == filter || owned!.any((entry) => !entry.tags.contains(tag)))
          tag,
    ];
    void selectTag(JournalTag? tag) {
      if (!mounted ||
          !identical(store, ref.read(localStoreProvider)) ||
          !identical(entries, ref.read(journalEntriesProvider)) ||
          _view != _JournalView.entries ||
          !TickerMode.valuesOf(context).enabled ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      setState(() {
        _tagFilter = tag;
        _cancelAnniversaryRead();
      });
    }

    final list = owned == null
        ? null
        : switch (_view) {
            _JournalView.entries =>
              filter == null
                  ? owned
                  : owned
                        .where((entry) => entry.tags.contains(filter))
                        .toList(),
            _JournalView.prayingFor => JournalPrayers.prayingFor(owned),
            _JournalView.answered => JournalPrayers.answered(owned),
          };
    final sabbath = ref.watch(sabbathTodayProvider);
    final showSelfCheck =
        widget.onSelfCheck != null &&
        sabbath &&
        owned != null &&
        !entries.isLoading &&
        _view == _JournalView.entries;
    final savedSelfCheck = owned
        ?.where(
          (entry) => entry.day == today && entry.source == JournalSource.watch,
        )
        .firstOrNull;
    if (_selectedSelfCheckId != savedSelfCheck?.id) {
      _selectedSelfCheckId = savedSelfCheck?.id;
      _readingSelfCheck = null;
      _selfCheckReadFailed = false;
    }
    final anniversary =
        _view == _JournalView.entries && filter == null && owned != null
        ? onThisDay(owned, today)
        : null;
    // A delayed tap or notice belongs only to the card that issued it.
    // Leaving and returning to Walk must not resume an old navigation.
    final key = anniversary == null || !_journalIsVisible
        ? null
        : (today, anniversary.entry.id, anniversary.entry.revision);
    if (key != _anniversaryKey) {
      _anniversaryKey = key;
      _cancelAnniversaryRead();
    }
    final retry = _retry;
    final undo = _undo;
    final readRequest = _readingSelfCheck;
    final canOpenMovedPrayer =
        undo != null && (owned?.any(undo.matchesMovedPrayer) ?? false);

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
              if (showSelfCheck) ...[
                const SizedBox(height: FsSpacing.heroGap),
                _SelfCheckCard(
                  done: savedSelfCheck != null,
                  durable: durable,
                  readFailed: _selfCheckReadFailed,
                  reading: readRequest != null,
                  onCancelRead: readRequest == null
                      ? null
                      : () {
                          if (mounted &&
                              identical(_readingSelfCheck, readRequest)) {
                            setState(() => _readingSelfCheck = null);
                          }
                        },
                  onRead: savedSelfCheck == null
                      ? null
                      : () => _readSelfCheck(store, today, savedSelfCheck.id),
                  onStart: () => _startSelfCheck(store, today),
                ),
              ],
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
                      onSelected: (_) => setState(() {
                        if (_view != view) {
                          _readingSelfCheck = null;
                          _selfCheckReadFailed = false;
                        }
                        _view = view;
                        _cancelAnniversaryRead();
                      }),
                    ),
                ],
              ),
              if (_view == _JournalView.entries && options.isNotEmpty) ...[
                const SizedBox(height: FsSpacing.heroGap),
                Text('Filter by tag', style: FsText.bodySmall),
                Wrap(
                  spacing: FsSpacing.heroGap,
                  children: [
                    for (final tag in options)
                      ChoiceChip(
                        key: _tagChipKeys.putIfAbsent(tag, UniqueKey.new),
                        label: Text(tag.label),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        selected: filter == tag,
                        onSelected: (selected) =>
                            selectTag(selected ? tag : null),
                      ),
                    if (filter != null)
                      FsButton.ghost(
                        label: 'Clear filter',
                        semanticLabel: 'Clear tag filter',
                        onPressed: () => selectTag(null),
                      ),
                  ],
                ),
              ],
              if (anniversary != null) ...[
                const SizedBox(height: FsSpacing.heroGap),
                _OnThisDayCard(
                  back: anniversary,
                  onRead: _openingAnniversary == null
                      ? () => _readAnniversary(store, today, anniversary)
                      : null,
                ),
                if (_anniversaryMessage case final message?) ...<Widget>[
                  const SizedBox(height: FsSpacing.heroGap),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: FsText.bodySmall.copyWith(color: colors.text),
                    ),
                  ),
                ],
              ],
              if (_message case final message?) ...<Widget>[
                const SizedBox(height: FsSpacing.heroGap),
                Column(
                  key: _statusKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                      Wrap(
                        spacing: FsSpacing.heroGap,
                        children: <Widget>[
                          FsButton.ghost(
                            label: 'Undo',
                            semanticLabel: 'Undo prayer update',
                            onPressed: () => _undoUpdate(undo),
                          ),
                          if (canOpenMovedPrayer)
                            FsButton.ghost(
                              label: 'Open prayer',
                              onPressed: _openingPrayer == null
                                  ? () => _openMovedPrayer(store, undo)
                                  : null,
                            ),
                        ],
                      ),
                  ],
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
                  if (!_needsVerification(entry))
                    _EntryRow(
                      entry: entry,
                      when: journalWhen(entry, today),
                      onOpen: () {
                        if (mounted &&
                            _journalIsVisible &&
                            !_needsVerification(entry) &&
                            identical(store, ref.read(localStoreProvider))) {
                          widget.onOpenEntry(entry.id);
                        }
                      },
                      onUpdatePrayer:
                          !_prayerBusy &&
                              (retry == null ||
                                  retry.change.entryId != entry.id)
                          ? () => _setPrayerStatus(store, entry)
                          : null,
                    ),
              if (list?.any(_needsVerification) ?? false) ...<Widget>[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Some entries could not be verified.',
                    style: FsText.bodySmall.copyWith(color: colors.text),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FsButton.ghost(
                    label: 'Retry entries',
                    onPressed: () => _verifyRows(store),
                  ),
                ),
              ],
              if (list == null && failed) ...<Widget>[
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FsButton.ghost(
                    label: 'Try again',
                    onPressed: () {
                      if (!mounted ||
                          !identical(store, ref.read(localStoreProvider))) {
                        return;
                      }
                      final current = ref.read(journalEntriesProvider);
                      if (current.hasError && !current.isLoading) {
                        ref.invalidate(journalEntriesProvider);
                      }
                    },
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

const _changedPrayerMessage =
    'This entry has changed or was removed. Check your journal.';

const _openRetryMessage = 'Could not open this entry. Try again.';

/// The original operation and date needed to retry it or reverse it.
class _PrayerUpdate {
  const _PrayerUpdate(this.change, this.previousDate, {this.isUndo = false});

  final JournalChange change;
  final LocalDate? previousDate;
  final bool isUndo;

  String get moveMessage => change.answeredOn == null
      ? 'Prayer moved to Praying for.'
      : 'Prayer moved to Answered.';

  bool matchesMovedPrayer(JournalEntry entry) =>
      entry.ownerId == change.ownerId &&
      entry.id == change.entryId &&
      entry.isPrayer &&
      entry.revision == change.baseRevision! + 1 &&
      entry.answeredOn == change.answeredOn;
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

/// "On this day, one year ago, Nov 10, 2025", and "Read it". It shows none
/// of his words, drawn or to a screen reader: an old entry can be a hard
/// one, and someone may be looking at his screen. The tap is his choice.
class _OnThisDayCard extends StatelessWidget {
  const _OnThisDayCard({required this.back, required this.onRead});

  final OnThisDay back;
  final VoidCallback? onRead;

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
    required this.readFailed,
    required this.reading,
    required this.onCancelRead,
    required this.onStart,
    required this.onRead,
  });

  final bool done;
  final bool durable;
  final bool readFailed;
  final bool reading;
  final VoidCallback? onCancelRead;
  final VoidCallback onStart;
  final VoidCallback? onRead;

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
          ] else ...<Widget>[
            if (reading)
              Semantics(
                liveRegion: true,
                child: const Text('Opening your saved answers…'),
              ),
            if (readFailed)
              Semantics(
                liveRegion: true,
                child: const Text(
                  'Could not open your saved answers. Try again.',
                ),
              ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FsButton.mini(
                key: ValueKey<String>(
                  reading ? 'fs-self-check-cancel-read' : 'fs-self-check-read',
                ),
                label: reading ? 'Cancel' : 'Read answers',
                semanticLabel: reading
                    ? 'Cancel opening saved answers'
                    : 'Read your saved Sabbath answers',
                onPressed: reading ? onCancelRead : onRead,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
