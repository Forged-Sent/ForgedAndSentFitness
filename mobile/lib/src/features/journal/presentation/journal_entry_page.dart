import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../../../core/stay_while_busy.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_ruled.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_text_area.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart';
import 'journal_view_model.dart';

/// What the entry page says, in each case.
abstract final class JournalEntryText {
  static const String private =
      'Private. Write about anything: a lift, your work, your family, your '
      'faith. Only you can read your journal. It is never scored.';
  static const String hint = 'Write it down.';
  static const String empty = 'Write something first.';
  static const String tooLong = 'Shorten your entry before saving.';
  static const String failed =
      'That did not save. Your entry is still here. Try again.';
  static const String deleteFailed =
      'That did not delete. Your entry is still here. Try again.';
  static const String deleteChanged =
      'This entry changed. Reopen it before deleting.';
  static const String delete = 'Delete this entry';
  static const String deleteSure = 'Tap again to delete this entry';
  static const String gone = 'This entry is no longer in your journal.';

  /// A save was refused because the entry was changed or deleted
  /// somewhere else after this page was filled from it.
  static const String separate = journalSeparateNotice;
}

/// The workout a new entry is about: what "Write about this workout" on a
/// finished workout's summary hands to the entry page.
///
/// It goes with the page's address as the route's extra, never in the
/// address. It holds the workout's day and title and nothing else of it:
/// no set, no weight and no id, so nothing written here can find its way
/// back to the workout.
class AboutWorkout {
  const AboutWorkout({required this.day, required this.title}) : _store = null;

  AboutWorkout.fromStore({
    required LocalStore store,
    required this.day,
    required this.title,
  }) : _store = WeakReference(store);

  final LocalDate day;
  final String title;

  // Route history may keep the extra after its store closes.
  final WeakReference<LocalStore>? _store;

  bool belongsTo(LocalStore store) => identical(_store?.target, store);

  /// The entry's question line: "Workout, Tue, Dec 8: Full Body A".
  String get question => 'Workout, ${shortDate(day)}: $title';
}

/// One entry, open to be written or changed.
///
/// With an [entryId] it edits that entry and can delete it. Without one it
/// writes a new entry. The prototype's `openJournal` dialog, as a page: a
/// page keeps the box above the keyboard and gives Android's back button
/// one clear meaning. Leaving without saving keeps nothing, as closing the
/// prototype's dialog does.
class JournalEntryPage extends ConsumerStatefulWidget {
  const JournalEntryPage({
    super.key,
    this.entryId,
    required this.onDone,
    this.about,
    this.onSaved,
  }) : assert(entryId == null || about == null);

  /// The entry to edit, or null to write a new one.
  final String? entryId;

  /// Leaves the page: to the Journal page, or to the workout a new entry
  /// is about.
  final VoidCallback onDone;

  /// The workout a new entry is about, or null.
  final AboutWorkout? about;

  /// Leaves the page after a save, with the id of the entry that was saved.
  /// Null when that is no different from [onDone].
  ///
  /// Whoever is told must not say "saved" from this alone: he can have
  /// deleted the entry on another tab since. [journalHasEntryProvider] says
  /// whether it is in his journal.
  final void Function(String entryId)? onSaved;

  @override
  ConsumerState<JournalEntryPage> createState() => _JournalEntryPageState();
}

class _JournalEntryPageState extends ConsumerState<JournalEntryPage> {
  late final LocalStore _openedWith = ref.read(localStoreProvider);
  bool _storeChanged = false;

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(localStoreProvider);
    _storeChanged |=
        !identical(store, _openedWith) ||
        widget.about?.belongsTo(store) == false;
    if (_storeChanged) {
      // Drop the controller, pending confirmation and route hold together.
      // A matching owner or entry id does not identify a local store.
      return _EntryNotice(
        message: 'Your journal changed. Go back to open it again.',
        onBack: widget.onDone,
      );
    }
    return _EntryEditor(page: widget, store: store);
  }
}

class _EntryEditor extends ConsumerStatefulWidget {
  const _EntryEditor({required this.page, required this.store});

  final JournalEntryPage page;
  final LocalStore store;

  @override
  ConsumerState<_EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends ConsumerState<_EntryEditor> {
  bool get _active =>
      mounted && identical(widget.store, ref.read(localStoreProvider));

  final TextEditingController _text = TextEditingController();

  /// The entry's text has been put in the box. Done once, so what he types
  /// is not replaced when the list is read again.
  bool _filled = false;

  /// The revision of the entry the box was filled from. A save names it,
  /// so words he was never shown here are not replaced.
  int? _filledRevision;

  /// The words the box was filled with: what is in the box and is not
  /// these is his, typed here and not yet saved.
  String? _filledText;
  Set<JournalTag> _tags = const <JournalTag>{};
  bool _requiresReopen = false;

  /// The id of every change this page has sent for its entry, stored or
  /// not: a save of its own that was stored without an answer is not
  /// "somewhere else".
  final Set<String> _sent = <String>{};

  /// True once a save was refused because the entry was changed or deleted
  /// somewhere else, or once the entry was deleted somewhere else while he
  /// had words here that were not saved. His words stay in the box and are
  /// no longer that entry's: the page goes on as a new entry.
  bool _separate = false;

  /// For a new entry: its id and time, made at the first save attempt and
  /// kept through every retry, so a retry can never make a second entry.
  String? _newId;
  DateTime? _newAt;

  /// The last save sent and not known to have been stored: its change id
  /// and its content. Trying the same content again sends the same change.
  ({String changeId, String text, Set<JournalTag> tags})? _attempt;

  /// While a save or a delete is on its way he stays on the page.
  final StayWhileBusy _stay = StayWhileBusy();

  bool get _busy => _stay.busy;
  set _busy(bool busy) => _stay.busy = busy;

  /// Set once a save or a delete was stored: how the page then leaves. It
  /// leaves only while it is on screen, so an answer that comes after he went
  /// to another tab does not take him away from there; the page leaves once
  /// he comes back to it. Until then it stays busy, so nothing is saved a
  /// second time.
  VoidCallback? _leaving;
  String? _message;
  bool _deleteArmed = false;
  bool _deleteConflict = false;
  String? _deleteChangeId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stay.follow(context);
  }

  @override
  void dispose() {
    _stay.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _save(JournalEntry? editing) async {
    if (!_active || _busy) return;
    final text = JournalText.clean(_text.text);
    if (text == null) {
      setState(() {
        _message = _text.text.trim().isEmpty
            ? JournalEntryText.empty
            : JournalEntryText.tooLong;
      });
      return;
    }
    final String entryId;
    final DateTime at;
    if (editing != null) {
      entryId = editing.id;
      at = ref.read(clockProvider).now();
    } else {
      entryId = _newId ??= ref.read(eventIdProvider)();
      at = _newAt ??= ref.read(clockProvider).now();
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final previous = _attempt;
    final attempt =
        previous != null &&
            previous.text == text &&
            setEquals(previous.tags, _tags)
        ? previous
        : (changeId: ref.read(eventIdProvider)(), text: text, tags: _tags);
    final knownChanges = Set<String>.of(_sent);
    _attempt = attempt;
    final about = widget.page.about;
    // Recorded before the answer comes: a save can be stored and its
    // answer lost.
    _sent.add(attempt.changeId);
    final result = await ref
        .read(journalActionsProvider)
        .save(
          changeId: attempt.changeId,
          entryId: entryId,
          text: text,
          at: at,
          baseRevision: editing == null ? null : _filledRevision,
          knownChanges: knownChanges,
          tags: attempt.tags,
          source: about == null ? JournalSource.pen : JournalSource.workout,
          prompt: about?.question ?? '',
        );
    if (!_active) return;
    switch (result) {
      case EntrySave.saved:
        final onSaved = widget.page.onSaved;
        setState(
          () => _leaving = onSaved == null
              ? widget.page.onDone
              : () => onSaved(entryId),
        );
      case EntrySave.failed:
        _notStored(() => _message = JournalEntryText.failed);
      case EntrySave.separate:
        // Nothing was written over the entry as it now stands.
        _notStored(() {
          // Once separate, the draft belongs to this page even if its
          // words match the entry that originally filled the editor.
          if (_separate || !_filled || _hasEditedWords) {
            _goOnAsNewEntry();
          } else {
            _requiresReopen = true;
          }
        });
    }
  }

  /// Says that a change was not stored, and lets him go only once that is on
  /// the screen: Back in the moment before it would take his words with it
  /// and leave him thinking they are kept.
  void _notStored(VoidCallback say) {
    setState(say);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_active) setState(() => _busy = false);
    });
  }

  /// His words stay in the box and stop being the entry's: the next save
  /// gets a new id and is its own entry, and the page says why.
  void _goOnAsNewEntry() {
    _separate = true;
    _newId = null;
    _newAt = null;
    _attempt = null;
    _sent.clear();
    _deleteArmed = false;
    _deleteConflict = false;
    _deleteChangeId = null;
    _message = JournalEntryText.separate;
  }

  /// Only independently edited words may become a new entry after a
  /// conflict. Changing tags alone does not make a copy of the old words.
  bool get _hasEditedWords {
    final text = _text.text.trim();
    return text.isNotEmpty && text != _filledText?.trim();
  }

  Future<void> _delete(JournalEntry entry) async {
    if (!_active || _busy || _deleteConflict) return;
    final revision = _filledRevision;
    if (revision == null || entry.ownerId != widget.store.ownerId) return;
    if (!_deleteArmed) {
      setState(() => _deleteArmed = true);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await ref
        .read(journalActionsProvider)
        .delete(
          changeId: _deleteChangeId ??= ref.read(eventIdProvider)(),
          entryId: entry.id,
          baseRevision: revision,
          knownChanges: _sent,
        );
    if (!_active) return;
    if (result == EntryDelete.deleted) {
      setState(() => _leaving = widget.page.onDone);
      return;
    }
    _notStored(() {
      _deleteArmed = false;
      _deleteConflict = result == EntryDelete.changed;
      if (!_deleteConflict) _message = JournalEntryText.deleteFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    // Another tab's pages are kept with their tickers off.
    if (TickerMode.valuesOf(context).enabled && _leaving != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _leaveStored());
    }
    final colors = FsColors.of(context);
    final durable = ref.watch(journalDurableProvider);
    final today = ref.watch(todayDateProvider);
    final entries = ref.watch(journalEntriesProvider);

    JournalEntry? editing;
    if (widget.page.entryId != null && !_separate) {
      // Do not seed an editor from a previous store's cached list.
      final list = entries.isLoading || entries.hasError ? null : entries.value;
      if (list == null) {
        return _plain(
          entries.hasError && !entries.isLoading
              ? 'Your journal could not be read.'
              : 'Loading your entry…',
        );
      }
      for (final entry in list) {
        if (entry.id == widget.page.entryId && entry.ownerId == store.ownerId) {
          editing = entry;
        }
      }
      if (editing == null) {
        // His own save or delete is on its way; its answer decides.
        if (_busy) return _plain('');
        // Gone, and not from this page: deleted somewhere else, or never
        // here. With nothing of his in the box there is nothing to keep.
        if (!_hasEditedWords) return _plain(JournalEntryText.gone);
        // Deleted somewhere else while he was changing it here. The box
        // and what he typed stay; the page goes on as a new entry.
        _goOnAsNewEntry();
      } else if (_requiresReopen) {
        return _plain('This entry changed. Reopen it from your journal.');
      } else if (!_filled) {
        _filled = true;
        _filledRevision = editing.revision;
        _filledText = editing.text;
        _tags = editing.tags;
        _text.text = editing.text;
      }
    }
    final isNew = widget.page.entryId == null || _separate;
    final message = [
      if (_message case final message?) message,
      if (_deleteConflict) JournalEntryText.deleteChanged,
    ].join(' ');

    final when = editing == null
        ? '${shortDate(today)} · ${clockTime(ref.read(clockProvider).now())}'
        : '${shortDate(editing.day)} · ${clockTime(editing.createdAtLocal)}';
    // The question the entry answers, or the workout it is about.
    final question = editing?.prompt ?? widget.page.about?.question ?? '';
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);

    // Not a lazy list: the page is short, and every control on it should
    // exist for a screen reader whether or not it is on screen.
    final page = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        20,
        FsSpacing.page,
        FsSpacing.pageBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FsPageBar(onBack: _leave, trailing: 'Write it down'),
          const SizedBox(height: FsSpacing.block),
          FsLabelCaps(when, style: FsText.kicker, color: colors.highlight),
          const SizedBox(height: 4),
          FsSectionHead(title: isNew ? 'Journal' : 'Edit your entry'),
          const SizedBox(height: 10),
          Text(JournalEntryText.private, style: note),
          if (question.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            FsRuled(
              color: colors.accent,
              child: Text(
                question,
                style: FsText.scriptureSmall.copyWith(color: colors.text),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FsTextArea(
            key: const ValueKey<String>('fs-entry-box'),
            controller: _text,
            semanticLabel: 'Your journal entry',
            hint: JournalEntryText.hint,
            maxLength: JournalText.maxLength,
            minLines: 7,
            enabled: !_busy,
          ),
          const SizedBox(height: FsSpacing.heroGap),
          Semantics(header: true, child: Text('Tags', style: note)),
          Wrap(
            spacing: FsSpacing.heroGap,
            children: <Widget>[
              for (final tag in JournalTag.values)
                FilterChip(
                  label: Text(tag.label),
                  selected: _tags.contains(tag),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: _busy
                      ? null
                      : (selected) => _chooseTag(tag, selected),
                ),
            ],
          ),
          if (!durable) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              journalNotSavedNotice,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
          ],
          Semantics(
            liveRegion: true,
            child: message.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      message,
                      key: const ValueKey<String>('fs-entry-message'),
                      style: FsText.bodySmall.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          FsButton(
            key: const ValueKey<String>('fs-entry-save'),
            label: _busy
                ? 'Saving…'
                : isNew
                ? 'Save'
                : 'Save changes',
            onPressed: _busy ? null : () => _save(editing),
          ),
          const SizedBox(height: 10),
          FsButton.ghost(
            key: const ValueKey<String>('fs-entry-close'),
            label: 'Close',
            onPressed: _busy ? null : _leave,
          ),
          if (editing != null && !_deleteConflict) ...<Widget>[
            const SizedBox(height: FsSpacing.block),
            Align(
              alignment: Alignment.centerLeft,
              child: FsButton.mini(
                key: const ValueKey<String>('fs-entry-delete'),
                label: _deleteArmed
                    ? JournalEntryText.deleteSure
                    : JournalEntryText.delete,
                onPressed: _busy ? null : () => _delete(editing!),
              ),
            ),
          ],
        ],
      ),
    );
    // While a save or a delete is on its way he stays on the page: if it
    // fails, his words and the line that says so must still be here.
    return page;
  }

  void _chooseTag(JournalTag tag, bool selected) {
    if (!_active || _busy) return;
    final next = Set<JournalTag>.of(_tags);
    if (selected) {
      next.add(tag);
    } else {
      next.remove(tag);
    }
    setState(() {
      _tags = JournalTag.ordered(next);
      _deleteArmed = false;
    });
  }

  /// Leaves after a change was stored, if the page is the one drawn. Nothing
  /// is waited for between that look and the leaving, so no tap can come in
  /// between and be undone.
  void _leaveStored() {
    if (!_active || !TickerMode.valuesOf(context).enabled) return;
    final leave = _leaving;
    _leaving = null;
    leave?.call();
  }

  /// The page bar's Back, and Close. They wait while a change is on its way,
  /// also a tap that comes before the page is drawn again after Save.
  void _leave() {
    if (_active && !_busy) widget.page.onDone();
  }

  Widget _plain(String message) =>
      _EntryNotice(message: message, onBack: _leave);
}

class _EntryNotice extends StatelessWidget {
  const _EntryNotice({required this.message, required this.onBack});

  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        20,
        FsSpacing.page,
        FsSpacing.pageBottom,
      ),
      children: <Widget>[
        FsPageBar(onBack: onBack, trailing: 'Write it down'),
        const SizedBox(height: FsSpacing.block),
        Text(
          message,
          key: const ValueKey<String>('fs-entry-state'),
          style: FsText.body.copyWith(color: colors.text),
        ),
      ],
    );
  }
}
