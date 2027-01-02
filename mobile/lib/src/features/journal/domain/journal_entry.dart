import '../../../core/local_date.dart';

/// Where an entry was first written.
enum JournalSource {
  /// The "Write it down" box under the day's reading.
  devotional('devotional'),

  /// The pen: a new entry started from the Journal page or Today's header.
  pen('pen'),

  /// "Write about this workout" on a finished workout's summary (record
  /// `2026-12-06-journal-write-about-a-workout`, choice A). The entry's
  /// question names the workout's day and title, and that is all it holds
  /// of the workout.
  workout('workout'),

  /// A private Sabbath self-check.
  watch('watch');

  const JournalSource(this.stored);

  /// The word kept in the database.
  final String stored;

  static JournalSource parse(String stored) => values.firstWhere(
    (source) => source.stored == stored,
    orElse: () => throw FormatException('Not a journal source', stored),
  );
}

/// The instant and civil fields of a journal action, captured together
/// before waiting on storage or a later retry.
class JournalMoment {
  JournalMoment.capture(DateTime local)
    : utc = local.toUtc(),
      offset = local.timeZoneOffset,
      day = LocalDate.of(local);

  final DateTime utc;
  final Duration offset;
  final LocalDate day;
}

/// The rules for what a man may save as an entry's text.
abstract final class JournalText {
  /// The prototype's limit on the box (`maxlength="4000"`).
  static const int maxLength = 4000;

  /// The text as it is saved: without the blank space around it. Null when
  /// there is nothing to save or it is too long.
  static String? clean(String typed) {
    final text = typed.trim();
    if (text.isEmpty || text.length > maxLength) return null;
    return text;
  }
}

/// The eight tags he may put on an entry, in the order he sees them
/// (record `2026-12-06-journal-tags-and-prayers`, choice A).
///
/// He picks every tag himself: nothing in the app reads his words to pick
/// or suggest one. A tag is part of the entry's private content, as his
/// words are: it is kept through the same codec, cleared by a delete, and
/// never in a group read, a score, a log line or the change list.
enum JournalTag {
  workout('workout', 'Workout'),
  win('win', 'Win'),
  struggle('struggle', 'Struggle'),
  family('family', 'Family'),
  work('work', 'Work'),
  grateful('grateful', 'Grateful'),

  /// An entry tagged Prayer is listed under "Praying for" until he marks it
  /// answered, then under "Answered" with that date.
  prayer('prayer', 'Prayer'),
  godShowedMe('god', 'God showed me');

  const JournalTag(this.stored, this.label);

  /// The word kept in the entry's stored content: the prototype's key for
  /// the same tag. It never changes once written.
  final String stored;

  /// The tag as he sees it.
  final String label;

  /// The tag kept as [stored], or null for any other word.
  static JournalTag? tryParse(String stored) {
    for (final tag in values) {
      if (tag.stored == stored) return tag;
    }
    return null;
  }

  /// [tags] as an unmodifiable set in the order of [values], whatever order
  /// they were picked in.
  static Set<JournalTag> ordered(Iterable<JournalTag> tags) {
    final chosen = tags.toSet();
    return Set<JournalTag>.unmodifiable(values.where(chosen.contains));
  }
}

/// What an entry holds that is his alone: his words, the tags he picked
/// and the date he marked a prayer answered.
///
/// The Drift store writes all three as one text through the journal's
/// codec, so a codec that encrypts covers them all, and a delete clears
/// them together. [toString] shows none of them.
class JournalContent {
  JournalContent({
    required this.text,
    Set<JournalTag> tags = const <JournalTag>{},
    this.answeredOn,
  }) : tags = JournalTag.ordered(tags) {
    if (answeredOn != null && !this.tags.contains(JournalTag.prayer)) {
      throw ArgumentError('Only an entry tagged Prayer can be answered.');
    }
  }

  final String text;

  /// In the order of [JournalTag.values].
  final Set<JournalTag> tags;

  /// Set only on an entry tagged Prayer.
  final LocalDate? answeredOn;

  /// What an entry holds once [change], a save or a mark, is applied to
  /// it. [current] is what it holds now, or null when there is no entry.
  ///
  /// A save gives the entry its words. Its tags are [JournalChange.tags],
  /// or the entry's own when the save names none. The answered date stays
  /// only while the entry is still tagged Prayer, so taking the tag off
  /// clears it, and putting the tag back does not bring it back.
  ///
  /// A mark ([JournalChange.markAnswered], [JournalChange.reopen]) keeps
  /// the words and the tags and sets only the answered date. It gives null,
  /// and nothing may be written, when there is no entry or the entry is not
  /// tagged Prayer.
  ///
  /// Never for a delete: a delete clears everything.
  static JournalContent? after(JournalChange change, JournalContent? current) {
    assert(change.kind == JournalChangeKind.save, 'A delete clears it all');
    if (change.marksPrayer) {
      if (current == null || !current.tags.contains(JournalTag.prayer)) {
        return null;
      }
      return JournalContent(
        text: current.text,
        tags: current.tags,
        answeredOn: change.answeredOn,
      );
    }
    final tags = change.tags ?? current?.tags ?? const <JournalTag>{};
    return JournalContent(
      text: change.text,
      tags: tags,
      answeredOn: tags.contains(JournalTag.prayer) ? current?.answeredOn : null,
    );
  }

  @override
  String toString() => 'JournalContent(${text.length} characters)';
}

/// The Journal page's two lists of prayers, made from his entries as the
/// store sends them, newest first. Nothing here reads his words.
abstract final class JournalPrayers {
  /// "Praying for": entries tagged Prayer and not marked answered, in the
  /// order given.
  static List<JournalEntry> prayingFor(Iterable<JournalEntry> entries) =>
      List<JournalEntry>.unmodifiable(
        entries.where((entry) => entry.isPrayingFor),
      );

  /// "Answered": entries tagged Prayer and marked answered, the most
  /// recently answered first. Prayers answered on the same day keep the
  /// order given.
  static List<JournalEntry> answered(Iterable<JournalEntry> entries) {
    final marked = <(int, JournalEntry)>[
      for (final (index, entry) in entries.indexed)
        if (entry.isAnswered) (index, entry),
    ];
    marked.sort((a, b) {
      final byDay = b.$2.answeredOn!.compareTo(a.$2.answeredOn!);
      return byDay != 0 ? byDay : a.$1.compareTo(b.$1);
    });
    return List<JournalEntry>.unmodifiable(<JournalEntry>[
      for (final (_, entry) in marked) entry,
    ]);
  }
}

/// One private journal entry as it stands now.
///
/// Decision Q8: journal entries are kept on the device only. An entry is
/// private to its owner: it is never part of a shared document, a score, a
/// log line or an analytics event. [toString] leaves the words, the tags
/// and the answered date out so that printing an entry by accident cannot
/// leak them.
class JournalEntry {
  JournalEntry({
    required this.id,
    required this.ownerId,
    required this.day,
    required this.createdAtUtc,
    required this.utcOffset,
    required this.text,
    required this.source,
    required this.prompt,
    required this.revision,
    this.editedAtUtc,
    Set<JournalTag> tags = const <JournalTag>{},
    this.answeredOn,
  }) : tags = JournalTag.ordered(tags),
       assert(createdAtUtc.isUtc, 'createdAtUtc must be a UTC DateTime'),
       assert(
         answeredOn == null || tags.contains(JournalTag.prayer),
         'Only an entry tagged Prayer can be answered',
       );

  /// Client-generated once, when the entry is first saved, and its only
  /// key. Saving again with the same id changes this entry; it can never
  /// make a second one.
  final String id;

  final String ownerId;

  /// The local date the entry was first saved on (decision Q9's day
  /// boundary: the phone's date at that moment).
  final LocalDate day;

  /// When it was first saved, as an instant in UTC, and the phone's offset
  /// from UTC at that moment. Neither is folded into the other.
  final DateTime createdAtUtc;
  final Duration utcOffset;

  /// What he wrote.
  final String text;

  final JournalSource source;

  /// The reflection question the entry answers, for an entry written under
  /// a reading; the workout's day and title, for one written about a
  /// workout. Empty for an entry from the pen.
  final String prompt;

  /// When it was last changed, or null if it never was.
  final DateTime? editedAtUtc;

  /// How many times this entry has been written, counting from 1. A later
  /// sync would use it to tell a newer copy from an older one.
  final int revision;

  /// The tags he picked for it, in the order [JournalTag.values] lists
  /// them. Empty for an entry he tagged with nothing, and for every entry
  /// written before tags. Nothing in the app picks a tag for him.
  final Set<JournalTag> tags;

  /// For an entry tagged Prayer that he marked answered: the date on his
  /// phone when he did. Null while it is still prayed for, and on any entry
  /// not tagged Prayer.
  final LocalDate? answeredOn;

  /// Tagged Prayer.
  bool get isPrayer => tags.contains(JournalTag.prayer);

  /// Listed under "Praying for": tagged Prayer, not marked answered.
  bool get isPrayingFor => isPrayer && answeredOn == null;

  /// Listed under "Answered": tagged Prayer and marked answered.
  bool get isAnswered => isPrayer && answeredOn != null;

  /// His words, tags and answered date, as the store keeps them.
  JournalContent get content =>
      JournalContent(text: text, tags: tags, answeredOn: answeredOn);

  /// The time on his phone's clock when he first saved it.
  DateTime get createdAtLocal => createdAtUtc.add(utcOffset);

  @override
  String toString() =>
      'JournalEntry($id, $day, ${source.stored}, revision $revision, '
      '${text.length} characters)';
}

/// What a save or a delete asks the store to do.
enum JournalChangeKind {
  save('save'),
  delete('delete');

  const JournalChangeKind(this.stored);

  final String stored;
}

/// One save or one delete of one entry: the thing a man did, with the id it
/// was given on the phone.
///
/// The store writes the change and the entry it produces in one
/// transaction. The list of changes never holds any text; it is what a
/// later sync (decision Q8: not built) would work from.
class JournalChange {
  JournalChange._({
    required this.id,
    required this.ownerId,
    required this.entryId,
    required this.kind,
    required this.atUtc,
    required this.utcOffset,
    required this.day,
    required this.text,
    required this.source,
    required this.prompt,
    this.knownChanges,
    this.baseRevision,
    this.tags,
    this.marksPrayer = false,
    this.answeredOn,
  });

  /// Saves [text] as the entry [entryId]: a new entry if there is none with
  /// that id, otherwise a change to it.
  ///
  /// [knownChanges] and [baseRevision] are for a writer that may be out of
  /// date. [knownChanges] is the id of every change it has already sent
  /// for this entry, as a draft whose earlier save was never answered
  /// has. [baseRevision] is the revision of the entry its words were
  /// filled from, as a page that opened the entry to edit it has. When
  /// either is given, the save is applied only if the entry does not exist
  /// yet, or is still at [baseRevision], or its latest change is one of
  /// [knownChanges]. If someone else changed the entry since, nothing is
  /// written and the store answers [JournalOutcome.changedElsewhere], so
  /// the newer words are not replaced by older ones. With neither, the
  /// save is applied whatever the entry's history.
  ///
  /// [at] is the phone's local time. For a new entry it must be the time of
  /// the first save attempt, kept through every retry, so a retry writes
  /// the same entry on the same day.
  ///
  /// [tags] are the tags the entry is to have, exactly as he picked them;
  /// an empty set takes every tag off. Null, which every screen that edits
  /// only the words sends, keeps an existing entry's tags and its answered
  /// date, and gives a new entry none. A save that takes the Prayer tag off
  /// clears the answered date; putting the tag back does not bring the date
  /// back. Nothing reads [text] to pick a tag.
  ///
  /// Throws an [ArgumentError] if [text] is empty or too long. Screens
  /// check that first with [JournalText.clean].
  factory JournalChange.save({
    required String id,
    required String ownerId,
    required String entryId,
    required String text,
    required JournalSource source,
    required DateTime at,
    String prompt = '',
    Set<String>? knownChanges,
    int? baseRevision,
    Set<JournalTag>? tags,
  }) => JournalChange.saveAt(
    id: id,
    ownerId: ownerId,
    entryId: entryId,
    text: text,
    source: source,
    at: JournalMoment.capture(at),
    prompt: prompt,
    knownChanges: knownChanges,
    baseRevision: baseRevision,
    tags: tags,
  );

  /// Saves using the civil day and offset already captured by the caller.
  factory JournalChange.saveAt({
    required String id,
    required String ownerId,
    required String entryId,
    required String text,
    required JournalSource source,
    required JournalMoment at,
    String prompt = '',
    Set<String>? knownChanges,
    int? baseRevision,
    Set<JournalTag>? tags,
  }) {
    final clean = JournalText.clean(text);
    if (clean == null) {
      throw ArgumentError(
        'A journal entry needs some text, at most '
        '${JournalText.maxLength} characters.',
      );
    }
    return JournalChange._(
      id: id,
      ownerId: ownerId,
      entryId: entryId,
      kind: JournalChangeKind.save,
      atUtc: at.utc,
      utcOffset: at.offset,
      day: at.day,
      text: clean,
      source: source,
      prompt: prompt,
      knownChanges: knownChanges == null
          ? null
          : Set<String>.unmodifiable(knownChanges),
      baseRevision: baseRevision,
      tags: tags == null ? null : JournalTag.ordered(tags),
    );
  }

  /// Marks the entry [entryId], a prayer, answered on [answeredOn]: by
  /// default the local date of [at], the day he tapped "Mark answered". It
  /// moves from "Praying for" to "Answered", and keeps its words and tags.
  ///
  /// "Undo" is a change of its own, with its own [id]: after this, send
  /// [JournalChange.reopen]; after [JournalChange.reopen], send this with
  /// the date the prayer had before.
  ///
  /// Only an entry tagged Prayer can be answered. For an entry that is not,
  /// nothing is written and the store answers
  /// [JournalOutcome.changedElsewhere], since whoever showed it as a prayer
  /// was looking at an older copy; for no entry, [JournalOutcome.entryGone].
  /// [knownChanges] and [baseRevision] work as for [JournalChange.save].
  ///
  /// The change list records it as a save, and holds neither the tag nor
  /// the date: both are part of the entry's content.
  factory JournalChange.markAnswered({
    required String id,
    required String ownerId,
    required String entryId,
    required DateTime at,
    LocalDate? answeredOn,
    Set<String>? knownChanges,
    int? baseRevision,
  }) => JournalChange._mark(
    id: id,
    ownerId: ownerId,
    entryId: entryId,
    at: at,
    answeredOn: answeredOn ?? LocalDate.of(at),
    knownChanges: knownChanges,
    baseRevision: baseRevision,
  );

  /// Puts the prayer [entryId] back under "Praying for": its answered date
  /// is cleared, its words and tags are kept. The same rules as
  /// [JournalChange.markAnswered].
  factory JournalChange.reopen({
    required String id,
    required String ownerId,
    required String entryId,
    required DateTime at,
    Set<String>? knownChanges,
    int? baseRevision,
  }) => JournalChange._mark(
    id: id,
    ownerId: ownerId,
    entryId: entryId,
    at: at,
    answeredOn: null,
    knownChanges: knownChanges,
    baseRevision: baseRevision,
  );

  factory JournalChange._mark({
    required String id,
    required String ownerId,
    required String entryId,
    required DateTime at,
    required LocalDate? answeredOn,
    required Set<String>? knownChanges,
    required int? baseRevision,
  }) => JournalChange._(
    id: id,
    ownerId: ownerId,
    entryId: entryId,
    kind: JournalChangeKind.save,
    atUtc: at.toUtc(),
    utcOffset: at.timeZoneOffset,
    day: LocalDate.of(at),
    text: '',
    source: JournalSource.pen,
    prompt: '',
    knownChanges: knownChanges == null
        ? null
        : Set<String>.unmodifiable(knownChanges),
    baseRevision: baseRevision,
    marksPrayer: true,
    answeredOn: answeredOn,
  );

  /// Deletes the entry [entryId]. The editor can name the revision it
  /// displayed and its own saves, as it does when saving an edit.
  factory JournalChange.delete({
    required String id,
    required String ownerId,
    required String entryId,
    required DateTime at,
    int? baseRevision,
    Set<String>? knownChanges,
  }) => JournalChange._(
    id: id,
    ownerId: ownerId,
    entryId: entryId,
    kind: JournalChangeKind.delete,
    atUtc: at.toUtc(),
    utcOffset: at.timeZoneOffset,
    day: LocalDate.of(at),
    text: '',
    source: JournalSource.pen,
    prompt: '',
    baseRevision: baseRevision,
    knownChanges: knownChanges == null
        ? null
        : Set<String>.unmodifiable(knownChanges),
  );

  /// Client-generated, and the change's only key. Sending the same change
  /// twice applies it once.
  final String id;

  final String ownerId;
  final String entryId;
  final JournalChangeKind kind;

  /// When he tapped, as an instant in UTC, and the phone's offset then.
  final DateTime atUtc;
  final Duration utcOffset;

  /// The local date of the tap. A new entry is filed under it.
  final LocalDate day;

  /// For a save: the text, already cleaned. Empty for a delete.
  final String text;

  /// For a save that makes a new entry: where it was written and the
  /// question it answers. An existing entry keeps its own.
  final JournalSource source;
  final String prompt;

  /// The changes an editor already sent for this entry. A guarded change
  /// also accepts the editor's own save whose answer may have been lost.
  final Set<String>? knownChanges;

  /// The revision the editor's words were filled from, when it is known.
  final int? baseRevision;

  /// For a save: the tags the entry is to have, exactly; an empty set takes
  /// every tag off. Null keeps an existing entry's tags, and gives a new
  /// entry none. Null for a delete and for a change that [marksPrayer].
  final Set<JournalTag>? tags;

  /// True for a change made by [JournalChange.markAnswered] or
  /// [JournalChange.reopen]: it sets only whether a prayer is answered, and
  /// since when. Its [text] is empty; the entry keeps its words and tags.
  final bool marksPrayer;

  /// For a change that [marksPrayer]: the local date the prayer was
  /// answered on, or null to put it back under "Praying for". Null for
  /// every other change.
  final LocalDate? answeredOn;

  /// True for a change that says what its editor knew of the entry, and so
  /// is refused if the entry was changed somewhere else since.
  bool get guarded => knownChanges != null || baseRevision != null;

  @override
  String toString() =>
      'JournalChange($id, ${kind.stored}, entry $entryId, '
      '${text.length} characters)';
}

/// What the store did with a change.
enum JournalOutcome {
  /// The change was stored and the entry now reflects it.
  applied,

  /// This change is already stored, for this owner and this entry, and for
  /// a save the entry is still in the journal. Nothing was written.
  duplicate,

  /// The entry was deleted earlier (or, for a delete, never existed), also
  /// when the change is a save that was stored before the delete. The same
  /// answer is given for an entry or a change that is another owner's.
  /// Nothing was written.
  entryGone,

  /// The change said what its editor knew of the entry, and the entry is
  /// neither at that revision nor last changed by one of those changes: it
  /// was changed somewhere else since. Nothing was written, so the newer
  /// words stand.
  ///
  /// Also the answer to [JournalChange.markAnswered] or
  /// [JournalChange.reopen] for an entry that is not tagged Prayer: nothing
  /// was written.
  changedElsewhere,
}
