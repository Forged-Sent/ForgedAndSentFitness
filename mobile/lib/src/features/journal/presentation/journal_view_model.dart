import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../../workout/data/workout_library.dart' show workoutLibraryProvider;
import '../../workout/domain/workout_plan.dart' show PlanDayKind;
import '../../workout/presentation/workout_view_model.dart'
    show storedPlanProvider;
import '../domain/journal_entry.dart';
import '../domain/self_check.dart';

/// What every journal screen says where nothing is kept after the app
/// closes (the web preview).
const String journalNotSavedNotice = 'Nothing you write here is saved.';

/// What the box under the reading and the entry page say when the entry
/// his words belonged to was changed or deleted in his journal in the
/// meantime. His words stay in the box, and the next save writes them as
/// an entry of their own.
const String journalSeparateNotice =
    'Not saved yet. This entry was changed or deleted in your journal. '
    'Save again to keep these words as a new entry.';

/// His entries, newest first, straight from the store.
///
/// Riverpod's automatic retry is off, so a failure shows at once.
final journalEntriesProvider = StreamProvider<List<JournalEntry>>((ref) {
  final store = ref.watch(localStoreProvider);
  return store.journal.watchEntries(store.ownerId);
}, retry: (retryCount, error) => null);

/// Changes committed through this owner’s live journal repository.
final _journalGenerationProvider = StreamProvider.autoDispose
    .family<int, LocalStore>(
      (ref, store) => store.journal.watchGeneration(store.ownerId),
      retry: (_, _) => null,
    );

/// Reads from the store after the current generation, and never publishes a
/// result if a newer committed generation has overtaken the read.
final savedEntryProvider = StreamProvider.autoDispose
    .family<({int generation, JournalEntry? entry}), String>((ref, entryId) {
      final store = ref.watch(localStoreProvider);
      final state = ref.watch(_journalGenerationProvider(store));
      if (state.isLoading) return const Stream.empty();
      if (state.hasError) return Stream.error(state.error!);
      final generation = state.requireValue;
      return Stream.fromFuture(store.journal.entry(store.ownerId, entryId))
          .where((_) => generation == store.journal.generation(store.ownerId))
          .map((entry) => (generation: generation, entry: entry));
    }, retry: (_, _) => null);

/// Whether the entry with this id is in his journal now. False also while
/// the journal cannot be read: nothing then says that it is.
///
/// Another feature asks this and nothing more, so no words of his leave the
/// journal by it.
final journalHasEntryProvider = Provider.autoDispose.family<bool, String>((
  ref,
  entryId,
) {
  final entries = ref.watch(journalEntriesProvider);
  return !entries.isLoading &&
      !entries.hasError &&
      (entries.value?.any((entry) => entry.id == entryId) ?? false);
});

/// The weekly rest day of an active stored plan.
final sabbathTodayProvider = Provider<bool>(
  (ref) => ref.watch(sabbathOnProvider(ref.watch(todayDateProvider))),
);

final sabbathOnProvider = Provider.autoDispose.family<bool, LocalDate>((
  ref,
  day,
) {
  final storedPlan = ref.watch(storedPlanProvider);
  final workoutLibrary = ref.watch(workoutLibraryProvider);
  if (storedPlan.hasError ||
      storedPlan.isLoading ||
      workoutLibrary.hasError ||
      workoutLibrary.isLoading)
    return false;
  final plan = storedPlan.value;
  return plan != null &&
      day.weekday == plan.restWeekday &&
      workoutLibrary.value?.dayFor(plan, day).kind == PlanDayKind.rest;
});

/// Whether what he writes survives closing the app.
final journalDurableProvider = Provider<bool>(
  (ref) => ref.watch(localStoreProvider).journal.durable,
);

/// The line above an entry: "Today · Devotional", "Today · 7:30 AM",
/// "Yesterday", "Tue, Nov 10". An entry about a workout says so: "Today ·
/// Workout". The prototype's `jrWhen`.
String journalWhen(JournalEntry entry, LocalDate today) {
  final day = entry.day == today
      ? 'Today'
      : entry.day == today.previous
      ? 'Yesterday'
      : shortDate(entry.day);
  return switch (entry.source) {
    JournalSource.devotional => '$day · Devotional',
    JournalSource.watch => '$day · Sabbath self-check',
    JournalSource.workout => '$day · Workout',
    JournalSource.pen =>
      entry.day == today ? '$day · ${clockTime(entry.createdAtLocal)}' : day,
  };
}

/// Where the box under the reading stands.
enum DraftStatus {
  /// Nothing to say: he is writing, or has not started.
  idle,

  /// He tapped Save with nothing written.
  empty,

  /// The save is on its way to the database.
  saving,

  /// The transaction committed. Only now does the screen say "Saved".
  saved,

  /// The save did not commit. His text is still in the box.
  failed,
}

/// What he has written under today's reading and not yet saved.
///
/// It lives as long as the app is open, so leaving the reading and coming
/// back does not lose it. It is never written anywhere until he taps Save.
class DevotionalDraft {
  const DevotionalDraft({
    this.text = '',
    this.status = DraftStatus.idle,
    this.prompt,
    this.entryId,
    this.firstSaveAt,
    this.attempt,
    this.sent = const <String>{},
    this.clears = 0,
  });

  final String text;
  final DraftStatus status;

  /// The reflection question he was looking at when he began to write.
  /// The entry answers this one, also if midnight passes and the page
  /// moves on to the next day's reading before he saves. Null until he
  /// has typed something.
  final String? prompt;

  /// The id his entry will have. Made at the first save attempt and kept
  /// through every retry, so a retry can never make a second entry. The
  /// prototype's `jrDraftId`.
  final String? entryId;

  /// The moment of that first attempt. The entry is filed under its date.
  final DateTime? firstSaveAt;

  /// The last save that was sent and not known to have been stored: its
  /// change id and the exact text it carried. Trying the same text again
  /// sends the same change, so if the first one was stored after all the
  /// retry changes nothing.
  final ({String changeId, String text})? attempt;

  /// The id of every change this draft has sent for its entry, stored or
  /// not. A later save names them, so the store can tell an entry that is
  /// as this draft left it from one he has since changed in his journal.
  final Set<String> sent;

  /// Goes up each time the box is emptied by a save or a discard, so the
  /// screen knows to clear what is typed.
  final int clears;

  /// True when the entry this draft was saved as has since been changed or
  /// deleted in his journal. The draft no longer belongs to that entry: his
  /// words are still in the box, and saving them writes a separate entry.
  bool get separate => status == DraftStatus.failed && entryId == null;

  DevotionalDraft _with({
    String? text,
    DraftStatus? status,
    String? prompt,
    String? entryId,
    DateTime? firstSaveAt,
    ({String changeId, String text})? attempt,
  }) => DevotionalDraft(
    text: text ?? this.text,
    status: status ?? this.status,
    prompt: prompt ?? this.prompt,
    entryId: entryId ?? this.entryId,
    firstSaveAt: firstSaveAt ?? this.firstSaveAt,
    attempt: attempt ?? this.attempt,
    sent: sent,
    clears: clears,
  );
}

final devotionalDraftProvider =
    NotifierProvider<DevotionalDraftNotifier, DevotionalDraft>(
      DevotionalDraftNotifier.new,
    );

class DevotionalDraftNotifier extends Notifier<DevotionalDraft> {
  @override
  DevotionalDraft build() {
    // A different member's store starts with an empty box.
    ref.watch(localStoreProvider);
    return const DevotionalDraft();
  }

  /// He typed, with [prompt] on screen. A message about the last save no
  /// longer applies, except that a failed save keeps offering the retry.
  void typed(String text, {required String prompt}) {
    final draft = state;
    if (draft.status == DraftStatus.saving) return;
    // He has started once a save was tried, or while there are words in
    // the box. Emptying the box before any save is starting over.
    final started =
        draft.entryId != null ||
        (draft.text.trim().isNotEmpty && text.trim().isNotEmpty);
    state = DevotionalDraft(
      text: text,
      status: draft.status == DraftStatus.failed
          ? DraftStatus.failed
          : DraftStatus.idle,
      // The question is fixed when he starts, and let go if he empties
      // the box before ever trying to save.
      prompt: started
          ? draft.prompt
          : text.trim().isEmpty
          ? null
          : prompt,
      entryId: draft.entryId,
      firstSaveAt: draft.firstSaveAt,
      attempt: draft.attempt,
      sent: draft.sent,
      clears: draft.clears,
    );
  }

  /// Saves what is in the box as one journal entry. It answers the
  /// question he began with; [prompt], the one on screen now, is used only
  /// if the draft has none.
  Future<void> save({required String prompt}) async {
    final draft = state;
    if (draft.status == DraftStatus.saving) return;
    final text = JournalText.clean(draft.text);
    if (text == null) {
      state = draft._with(status: DraftStatus.empty);
      return;
    }

    final store = ref.read(localStoreProvider);
    final entryId = draft.entryId ?? ref.read(eventIdProvider)();
    final at = draft.firstSaveAt ?? ref.read(clockProvider).now();
    final answered = draft.prompt ?? prompt;
    final attempt = draft.attempt != null && draft.attempt!.text == text
        ? draft.attempt!
        : (changeId: ref.read(eventIdProvider)(), text: text);
    // Recorded before the answer comes: a save can be stored and its
    // answer lost.
    final sent = <String>{...draft.sent, attempt.changeId};
    final pending = DevotionalDraft(
      text: draft.text,
      status: DraftStatus.saving,
      prompt: answered,
      entryId: entryId,
      firstSaveAt: at,
      attempt: attempt,
      sent: sent,
      clears: draft.clears,
    );

    state = pending;

    JournalOutcome? outcome;
    try {
      outcome = await store.journal.apply(
        JournalChange.save(
          id: attempt.changeId,
          ownerId: store.ownerId,
          entryId: entryId,
          text: text,
          source: JournalSource.devotional,
          at: at,
          prompt: answered,
          // If he has changed this entry in his journal since an earlier
          // attempt of this draft was stored, his newer words stand.
          knownChanges: draft.sent,
        ),
      );
    } catch (_) {
      // Nothing about the failure is logged: the message could carry text.
      outcome = null;
    }
    // The notifier can survive a store replacement. Only the draft that
    // started this write can receive its answer.
    if (!ref.mounted ||
        !identical(store, ref.read(localStoreProvider)) ||
        !identical(state, pending)) {
      return;
    }

    if (outcome == JournalOutcome.applied ||
        outcome == JournalOutcome.duplicate) {
      state = DevotionalDraft(
        status: DraftStatus.saved,
        clears: draft.clears + 1,
      );
      return;
    }
    // The save did not commit, or its entry was deleted or changed in his
    // journal in the meantime. A deleted entry cannot be written again,
    // and one he has changed must not be replaced by this older draft, so
    // in both cases the next try gets a new id and is a separate entry.
    // Otherwise the ids are kept and the retry sends the same change.
    final gone =
        outcome == JournalOutcome.entryGone ||
        outcome == JournalOutcome.changedElsewhere;
    state = DevotionalDraft(
      text: draft.text,
      status: DraftStatus.failed,
      prompt: answered,
      entryId: gone ? null : entryId,
      firstSaveAt: gone ? null : at,
      attempt: gone ? null : attempt,
      sent: gone ? const <String>{} : sent,
      clears: draft.clears,
    );
  }

  /// Throws the draft away, so the next save starts a different entry.
  void discard() {
    if (state.status == DraftStatus.saving) return;
    state = DevotionalDraft(clears: state.clears + 1);
  }
}

/// What became of a save from the entry page.
enum EntrySave {
  /// The transaction committed: his words are the entry.
  saved,

  /// Nothing was stored. The same save can be tried again.
  failed,

  /// Nothing was stored, because the entry was changed or deleted
  /// somewhere else since this page was filled from it. His words are not
  /// that entry's any more.
  separate,
}

enum SelfCheckSave { saved, failed, separate, confirmAnother }

enum EntryDelete { deleted, changed, failed }

/// Saves and deletes from the entry page.
class JournalActions {
  JournalActions(this._ref);

  final Ref _ref;

  /// Saves [text] as the entry [entryId]. For a new entry, [at] is the
  /// time of its first save attempt.
  ///
  /// [changeId] names this save. A retry of the same text passes the same
  /// one, so a save that was stored without its answer coming back is not
  /// stored a second time.
  ///
  /// The page says what it knows of the entry, so that it never replaces
  /// words it has not shown him: [baseRevision], the revision its box was
  /// filled from (null for a new entry), and [knownChanges], every change
  /// the page itself has sent for this entry.
  ///
  /// [source] and [prompt] are a new entry's. The store keeps an entry's
  /// own through every later save.
  Future<EntrySave> save({
    required String changeId,
    required String entryId,
    required String text,
    required DateTime at,
    required int? baseRevision,
    required Set<String> knownChanges,
    JournalSource source = JournalSource.pen,
    String prompt = '',
    Set<JournalTag>? tags,
  }) async {
    final store = _ref.read(localStoreProvider);
    try {
      final outcome = await store.journal.apply(
        JournalChange.save(
          id: changeId,
          ownerId: store.ownerId,
          entryId: entryId,
          text: text,
          source: source,
          at: at,
          prompt: prompt,
          baseRevision: baseRevision,
          knownChanges: knownChanges,
          tags: tags,
        ),
      );
      return switch (outcome) {
        JournalOutcome.applied || JournalOutcome.duplicate => EntrySave.saved,
        JournalOutcome.entryGone ||
        JournalOutcome.changedElsewhere => EntrySave.separate,
      };
    } catch (_) {
      return EntrySave.failed;
    }
  }

  /// Creates a guarded change once, so Retry can send the same event even
  /// when the first attempt committed but its answer did not arrive.
  JournalChange prayerChange({
    required String entryId,
    required int revision,
    required LocalDate? answeredOn,
  }) {
    final store = _ref.read(localStoreProvider);
    final id = _ref.read(eventIdProvider)();
    final at = _ref.read(clockProvider).now();
    return answeredOn == null
        ? JournalChange.reopen(
            id: id,
            ownerId: store.ownerId,
            entryId: entryId,
            at: at,
            baseRevision: revision,
          )
        : JournalChange.markAnswered(
            id: id,
            ownerId: store.ownerId,
            entryId: entryId,
            at: at,
            baseRevision: revision,
            answeredOn: answeredOn,
          );
  }

  Future<EntrySave> applyPrayerChange(JournalChange change) async {
    final store = _ref.read(localStoreProvider);
    if (change.ownerId != store.ownerId) return EntrySave.separate;
    try {
      switch (await store.journal.apply(change)) {
        case JournalOutcome.applied:
          return EntrySave.saved;
        case JournalOutcome.duplicate:
          final current = await store.journal.entry(
            store.ownerId,
            change.entryId,
          );
          return current != null &&
                  current.isPrayer &&
                  current.revision == change.baseRevision! + 1 &&
                  current.answeredOn == change.answeredOn
              ? EntrySave.saved
              : EntrySave.separate;
        case JournalOutcome.entryGone:
        case JournalOutcome.changedElsewhere:
          return EntrySave.separate;
      }
    } catch (_) {
      return EntrySave.failed;
    }
  }

  Future<void> _selfCheckTurn = Future<void>.value();

  /// Links late saves to their eligible Sabbath while this store is open.
  /// The entry retains its actual save date. Only live entries count, so
  /// an attempted write with a lost answer is harmless until it is read.
  final Map<String, LocalDate> _lateSelfCheckSabbaths = {};

  /// Serializes the fresh read and write for forms open on different tabs.
  Future<SelfCheckSave> saveSelfCheck({
    required LocalStore store,
    required bool Function() isCurrent,
    required String changeId,
    required String entryId,
    required String text,
    required JournalMoment at,
    required LocalDate sabbath,
    required Set<String> knownChanges,
    required bool confirmedAnother,
  }) {
    final result = _selfCheckTurn.then((_) async {
      if (!_ref.mounted ||
          !isCurrent() ||
          !identical(store, _ref.read(localStoreProvider))) {
        return SelfCheckSave.failed;
      }
      try {
        final entries = await _ref.refresh(journalEntriesProvider.future);
        if (!_ref.mounted ||
            !isCurrent() ||
            !identical(store, _ref.read(localStoreProvider))) {
          return SelfCheckSave.failed;
        }
        final checks = entries.where(
          (entry) =>
              entry.ownerId == store.ownerId &&
              entry.source == JournalSource.watch,
        );
        final liveIds = checks.map((entry) => entry.id).toSet();
        _lateSelfCheckSabbaths.removeWhere((id, _) => !liveIds.contains(id));
        if (!confirmedAnother &&
            checks.any(
              (entry) =>
                  entry.id != entryId &&
                  (entry.day == sabbath ||
                      entry.day == at.day ||
                      _lateSelfCheckSabbaths[entry.id] == sabbath),
            )) {
          return SelfCheckSave.confirmAnother;
        }
        if (at.day != sabbath) _lateSelfCheckSabbaths[entryId] = sabbath;
        final change = JournalChange.saveAt(
          id: changeId,
          ownerId: store.ownerId,
          entryId: entryId,
          text: text,
          at: at,
          source: JournalSource.watch,
          prompt: SelfCheck.prompt,
          knownChanges: knownChanges,
        );
        final outcome = await store.journal.apply(change);
        if (outcome == JournalOutcome.applied) return SelfCheckSave.saved;
        if (outcome != JournalOutcome.duplicate) return SelfCheckSave.separate;

        // A duplicate confirms the event was stored, not that the entry
        // still contains this draft. Verify it against a fresh direct read.
        if (!_ref.mounted ||
            !isCurrent() ||
            !identical(store, _ref.read(localStoreProvider))) {
          return SelfCheckSave.failed;
        }
        final generation = store.journal.generation(store.ownerId);
        final history = await store.journal.changesFor(store.ownerId, entryId);
        if (!_ref.mounted ||
            !isCurrent() ||
            !identical(store, _ref.read(localStoreProvider)) ||
            generation != store.journal.generation(store.ownerId)) {
          return SelfCheckSave.failed;
        }
        final current = await store.journal.entry(store.ownerId, entryId);
        if (!_ref.mounted ||
            !isCurrent() ||
            !identical(store, _ref.read(localStoreProvider)) ||
            generation != store.journal.generation(store.ownerId)) {
          return SelfCheckSave.failed;
        }
        return current != null &&
                current.id == entryId &&
                current.ownerId == store.ownerId &&
                current.source == JournalSource.watch &&
                current.prompt == SelfCheck.prompt &&
                current.day == at.day &&
                current.createdAtUtc.millisecondsSinceEpoch ==
                    at.utc.millisecondsSinceEpoch &&
                current.utcOffset.inMinutes == at.offset.inMinutes &&
                history.any(
                  (saved) =>
                      saved.id == changeId &&
                      saved.kind == JournalChangeKind.save &&
                      saved.revision == current.revision,
                ) &&
                current.text == text
            ? SelfCheckSave.saved
            : SelfCheckSave.separate;
      } catch (_) {
        return SelfCheckSave.failed;
      }
    });
    _selfCheckTurn = result.then<void>((_) {});
    return result;
  }

  /// Deletes the entry only if it still matches the editor's version.
  Future<EntryDelete> delete({
    required String changeId,
    required String entryId,
    required int baseRevision,
    required Set<String> knownChanges,
  }) async {
    final store = _ref.read(localStoreProvider);
    try {
      final outcome = await store.journal.apply(
        JournalChange.delete(
          id: changeId,
          ownerId: store.ownerId,
          entryId: entryId,
          at: _ref.read(clockProvider).now(),
          baseRevision: baseRevision,
          knownChanges: knownChanges,
        ),
      );
      // Already gone is as good as deleted.
      return outcome == JournalOutcome.changedElsewhere
          ? EntryDelete.changed
          : EntryDelete.deleted;
    } catch (_) {
      return EntryDelete.failed;
    }
  }
}

final journalActionsProvider = Provider<JournalActions>((ref) {
  // The pending turn and late self-check associations belong to this
  // store's lifetime and cannot follow a profile replacement.
  ref.watch(localStoreProvider);
  return JournalActions(ref);
});
