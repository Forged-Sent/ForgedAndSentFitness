import 'package:drift/drift.dart';

import '../features/workout/domain/lift_note.dart';
import 'app_database.steps.dart';

part 'app_database.g.dart';

/// Every tap that checks or clears a box, in the order it happened here.
/// Rows are only ever added.
///
/// The event id is the only key (the maintainer's decision of 2026-11-11,
/// option A): storing the same event twice leaves one row. What a box
/// currently shows is not here; it is the matching row of [DayStates].
@DataClassName('CompletionEventRow')
class CompletionEvents extends Table {
  /// Client-generated UUID.
  TextColumn get id => text()();

  TextColumn get ownerId => text()();

  /// The local day the event belongs to, as `YYYY-MM-DD`.
  TextColumn get day => text()();

  TextColumn get item => text()();

  /// The state the tap asked for.
  BoolColumn get done => boolean()();

  /// This event's place in the order in which this database stored its
  /// events. It does not say which event sets a box: rule R2 does, from the
  /// chains, since an event from another phone can be stored after one that
  /// replaces it.
  IntColumn get counter => integer().unique()();

  /// When the tap happened: a UTC instant, and the phone's offset from UTC
  /// at that moment. For the record and for display only.
  IntColumn get tappedAtUtcMs => integer()();
  IntColumn get utcOffsetMinutes => integer()();

  /// The event that set the box when the tap was made, if any.
  TextColumn get replacesEventId => text().nullable()();

  /// Rule R2's chain length (schema version 5, S4a slice 3): 1 when the
  /// event replaces nothing, otherwise one more than that of the event it
  /// replaces. A file from before version 5 has it filled by the migration,
  /// which also links each event to the one before it in its box.
  IntColumn get chainLength => integer().withDefault(const Constant(1))();

  /// Where the event stands in the outbox (schema version 6, S4a slice 4):
  /// `pending`, `uploaded`, `refused` or `blocked`. Written with the event.
  /// Nothing is sent yet; every event is pending until the sync worker
  /// (slice 6) sends it.
  TextColumn get sendState => text().withDefault(const Constant('pending'))();

  /// Why the server refused it, when [sendState] is `refused`.
  TextColumn get refusalReason => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// What each box of each day currently shows, derived from the events and
/// written in the same transaction as the event that changed it.
@DataClassName('DayStateRow')
class DayStates extends Table {
  TextColumn get ownerId => text()();
  TextColumn get day => text()();
  TextColumn get item => text()();
  BoolColumn get done => boolean()();
  TextColumn get latestEventId => text()();
  IntColumn get latestCounter => integer()();

  @override
  Set<Column<Object>> get primaryKey => {ownerId, day, item};
}

/// Small device-only settings, such as the switch that shows preview point
/// values.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// What each private journal entry currently says (build step S2).
///
/// Decision Q8: journal entries are kept on the device only. The text is
/// written through a codec, and [bodyFormat] records the form it was
/// stored in, so entries can be encrypted later without a new table. The
/// revision and the kept row of a deleted entry are there for a later
/// sync; neither is built.
@UseRowClass(JournalEntryRow)
class JournalEntries extends Table {
  /// Client-generated UUID, made once when the entry is first saved.
  TextColumn get id => text()();

  TextColumn get ownerId => text()();

  /// The local day the entry was first saved on, as `YYYY-MM-DD`.
  TextColumn get day => text()();

  /// When it was first saved: a UTC instant, and the phone's offset from
  /// UTC at that moment.
  IntColumn get createdAtUtcMs => integer()();
  IntColumn get utcOffsetMinutes => integer()();

  /// What he wrote, in the form named by [bodyFormat]. Empty once deleted.
  TextColumn get body => text()();
  TextColumn get bodyFormat => text()();

  /// Where it was written: `devotional`, `pen` or `workout`.
  TextColumn get source => text()();

  /// The reflection question it answers, if any. Empty once deleted.
  TextColumn get prompt => text()();

  IntColumn get editedAtUtcMs => integer().nullable()();

  /// Set when he deletes the entry. The row stays, without its words, so
  /// a later sync can tell other devices it is gone.
  IntColumn get deletedAtUtcMs => integer().nullable()();

  /// How many times this entry has been written, counting from 1.
  IntColumn get revision => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A row of [JournalEntries] as read from the database.
///
/// Written by hand, not generated, for one reason: a generated row prints
/// every column, and this one must never print [body] or [prompt].
class JournalEntryRow {
  const JournalEntryRow({
    required this.id,
    required this.ownerId,
    required this.day,
    required this.createdAtUtcMs,
    required this.utcOffsetMinutes,
    required this.body,
    required this.bodyFormat,
    required this.source,
    required this.prompt,
    required this.revision,
    this.editedAtUtcMs,
    this.deletedAtUtcMs,
  });

  final String id;
  final String ownerId;
  final String day;
  final int createdAtUtcMs;
  final int utcOffsetMinutes;
  final String body;
  final String bodyFormat;
  final String source;
  final String prompt;
  final int? editedAtUtcMs;
  final int? deletedAtUtcMs;
  final int revision;

  @override
  String toString() =>
      'JournalEntryRow($id, $day, $source, $bodyFormat, revision $revision, '
      '${body.length} stored characters'
      '${deletedAtUtcMs == null ? '' : ', deleted'})';
}

/// Every save and delete of a journal entry, in the order it happened
/// here. Rows are only ever added, and they never hold any text.
@DataClassName('JournalChangeRow')
class JournalChanges extends Table {
  /// Client-generated UUID.
  TextColumn get id => text()();

  TextColumn get ownerId => text()();
  TextColumn get entryId => text()();

  /// `save` or `delete`.
  TextColumn get kind => text()();

  /// The entry's revision once this change was applied.
  IntColumn get revision => integer()();

  /// This change's place in this database's order of journal changes.
  IntColumn get counter => integer().unique()();

  IntColumn get atUtcMs => integer()();
  IntColumn get utcOffsetMinutes => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The member's workout plan: which program he follows and how its days
/// fall on his week. One row per owner. Added in schema version 3.
///
/// Weekdays are numbered as `LocalDate.weekday` numbers them: Monday is 1
/// and Sunday is 7.
@DataClassName('WorkoutPlanRow')
class WorkoutPlans extends Table {
  TextColumn get ownerId => text()();

  TextColumn get program => text()();

  /// The equipment setup the movement names are shown for.
  TextColumn get equipment => text()();

  /// The weekly rest day.
  IntColumn get restWeekday => integer()();

  /// The three lifting weekdays, in order from the day after the rest day,
  /// as `1,3,5`.
  TextColumn get liftWeekdays => text()();

  /// Whether the optional fourth training day is on.
  BoolColumn get fourthDay => boolean()();

  /// The first day of the plan's first week, as `YYYY-MM-DD`: always the
  /// day after a rest day.
  TextColumn get startDay => text()();

  /// Whether the app made this plan by itself (schema version 6, S4a slice
  /// 4, W3). A plan the app made is never sent over a plan his account
  /// holds; a plan he set is.
  BoolColumn get madeByApp => boolean().withDefault(const Constant(true))();

  /// Where the plan stands in the outbox: `none`, `pending`, `uploaded` or
  /// `refused`. Written with the plan.
  TextColumn get sendState => text().withDefault(const Constant('none'))();

  /// Why the server refused it, when [sendState] is `refused`.
  TextColumn get refusalReason => text().nullable()();

  /// The id of the plan's latest change he made (a lowercase UUID), sent
  /// with it and read back to confirm it. Null for a plan the app made.
  TextColumn get latestChangeId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {ownerId};
}

/// One workout the member started. Added in schema version 3.
///
/// A session belongs to the local day it was started on and keeps that day
/// for good, so it can be finished after midnight. It carries its own copy
/// of what the plan said that day; nothing here points back into the plan,
/// so changing the plan later cannot change a session.
///
/// Since schema version 6 a day can hold more than one session, so the key
/// of one session per owner per day is gone; this index takes its place
/// for the reads by owner and day, and allows more than one row.
@DataClassName('WorkoutSessionRow')
@TableIndex(name: 'workout_sessions_owner_day', columns: {#ownerId, #day})
class WorkoutSessions extends Table {
  /// Client-generated UUID.
  TextColumn get id => text()();

  TextColumn get ownerId => text()();

  /// The local day the session was started on, as `YYYY-MM-DD`.
  TextColumn get day => text()();

  TextColumn get program => text()();

  /// The plan's day and week numbers when the session was started. For the
  /// line above the title only; nothing is looked up by them.
  IntColumn get planDay => integer()();
  IntColumn get planWeek => integer()();

  TextColumn get title => text()();
  TextColumn get sessionType => text()();
  IntColumn get minutes => integer()();

  /// When Amen was tapped: a UTC instant, and the phone's offset from UTC
  /// at that moment. The workout clock is worked out from this.
  IntColumn get startedAtUtcMs => integer()();
  IntColumn get startUtcOffsetMinutes => integer()();

  /// When the session was finished. Null while it is in progress.
  IntColumn get finishedAtUtcMs => integer().nullable()();
  IntColumn get finishUtcOffsetMinutes => integer().nullable()();

  /// The id of the completion event that finishing this session records,
  /// made when the session was started. Finishing twice therefore records
  /// one completion.
  TextColumn get finishEventId => text()();

  /// The places of the exercises that are done as one superset, counted
  /// from 0 and joined by commas, for example `5,6`: the plan's mark for
  /// the day, copied when the session was started. Null for a session
  /// with no superset, and for every session started before this column
  /// existed (schema version 4): those are drawn with no group.
  TextColumn get supersetPlaces => text().nullable()();

  /// Where a finished workout stands in the outbox (schema version 6, S4a
  /// slice 4): `pending`, `uploaded`, `refused` or `blocked`, written in the
  /// same transaction as the finish. Null while the workout is in progress:
  /// nothing of a workout in progress is ever sent (W1).
  TextColumn get sendState => text().nullable()();

  /// Why the server refused it, when [sendState] is `refused`.
  TextColumn get refusalReason => text().nullable()();

  /// No key of one session per owner per day since schema version 6: a day
  /// can hold a second workout, downloaded from his other phone or moved
  /// from the signed-out profile (W1). Starting a workout still refuses a
  /// second start that day; `startSession` checks, in one transaction with
  /// its insert.
  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One exercise of a session, as the plan prescribed it when the session
/// was started. Added in schema version 3.
@DataClassName('WorkoutExerciseRow')
@TableIndex(name: 'workout_exercises_session', columns: {#sessionId})
@TableIndex(name: 'workout_exercises_movement', columns: {#movementId})
class WorkoutExercises extends Table {
  /// Client-generated UUID.
  TextColumn get id => text()();

  TextColumn get sessionId => text().references(WorkoutSessions, #id)();

  /// Where the exercise stands on the page. For display order only: "last
  /// time" is found by [movementId], never by this.
  IntColumn get position => integer()();

  /// The movement's key in the workout library.
  TextColumn get movementId => text()();

  /// The name shown for the member's equipment.
  TextColumn get name => text()();

  /// The prescription text, for example `3 x 5 (RPE 7, rest 2 min)`.
  TextColumn get prescription => text()();

  /// What a set of this exercise records: `reps`, `seconds`, or `tick` for
  /// an exercise that is only marked done.
  TextColumn get measure => text()();

  /// Whether a set needs a weight: `required`, `optional` (a bodyweight
  /// lift that can be loaded) or `none`.
  TextColumn get weightMode => text()();

  /// The rest timer's full length in seconds.
  IntColumn get restBaseSeconds => integer()();

  /// The UTC instant the running rest timer reaches zero. Null when it is
  /// not running.
  IntColumn get restEndsAtUtcMs => integer().nullable()();

  /// The seconds left on a paused rest timer. Null when it is not paused.
  IntColumn get restPausedSeconds => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One set of an exercise. Added in schema version 3.
@DataClassName('WorkoutSetRow')
@TableIndex(name: 'workout_sets_exercise', columns: {#exerciseId})
class WorkoutSets extends Table {
  /// Client-generated UUID.
  TextColumn get id => text()();

  TextColumn get exerciseId => text().references(WorkoutExercises, #id)();

  IntColumn get position => integer()();

  /// What the plan asked for in this set, for example `5` or `25 sec`.
  TextColumn get target => text()();

  /// Reps done, or seconds for a timed set. Null until entered.
  IntColumn get reps => integer().nullable()();

  /// The weight on the bar in pounds, or the weight added to a bodyweight
  /// lift. Never the member's body weight. Null until entered.
  RealColumn get weightLb => real().nullable()();

  /// False for every set recorded before version 7.
  BoolColumn get isWarmUp => boolean().withDefault(const Constant(false))();

  /// For an exercise that is only marked done.
  BoolColumn get ticked => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A lift reminder stays in the owner's local file. Workout rows and the
/// outbox have no reference to this table.
@UseRowClass(LiftNote)
class LiftNotes extends Table {
  TextColumn get ownerId => text()();
  TextColumn get movementId => text()();
  TextColumn get sessionId => text()();
  IntColumn get sessionStartedAtUtcMs => integer()();
  TextColumn get changeId => text()();
  TextColumn get body => text().map(const _LiftNoteTextConverter())();

  @override
  Set<Column<Object>> get primaryKey => {ownerId, movementId};
}

class _LiftNoteTextConverter extends TypeConverter<LiftNoteText, String> {
  const _LiftNoteTextConverter();

  @override
  LiftNoteText fromSql(String fromDb) => LiftNoteText(fromDb);

  @override
  String toSql(LiftNoteText value) => value.value;
}

/// One member's local data. There is one database file per owner id, so one
/// member's rows cannot appear for another.
///
/// Schema versions:
/// 1. The day's boxes and settings (build step S1).
/// 2. The journal tables (build step S2).
/// 3. Workout plans, sessions, exercises and sets (build step S3).
/// 4. A session keeps its day's superset mark: one new column on the
///    sessions table. Sessions already there keep it empty.
/// 5. Each completion event's chain length, for rule R2 (S4a slice 3).
///    The events already there are also linked again, each to the one
///    before it in its box: the one step that changes stored rows.
/// 6. What sync needs on the phone (S4a slice 4): the send state of each
///    event and of each finished workout, the plan's mark, send state and
///    latest change, and no key of one session per day.
/// 7. Whether each workout set is a warm-up.
/// 8. Device-only lift notes, stored apart from workout rows.
///
/// Each version's schema is frozen in `drift_schemas/`, and the tests in
/// `test/storage/` prove that a file of every earlier version opens in this
/// one with its rows intact, apart from those links.
@DriftDatabase(
  tables: [
    CompletionEvents,
    DayStates,
    AppSettings,
    JournalEntries,
    JournalChanges,
    WorkoutPlans,
    WorkoutSessions,
    WorkoutExercises,
    WorkoutSets,
    LiftNotes,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) => m.createAll(),
    onUpgrade: (Migrator m, int from, int to) => m.runMigrationSteps(
      from: from,
      to: to,
      // A step is applied completely or not at all, so a phone that loses
      // power halfway through is not left with half the new tables.
      steps: (int version, GeneratedDatabase database) =>
          database.transaction(() => _upgradeSteps(version, database)),
    ),
    beforeOpen: (OpeningDetails details) async {
      // SQLite checks references between tables only when asked to.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

/// What each schema version adds to the one before it. Written against the
/// frozen schema of the version it produces, not against the tables above,
/// so a later change to a table cannot change an old step.
final _upgradeSteps = migrationSteps(
  // In every step, a table, an index or a column that is already there is
  // left alone.
  // The new version number is recorded after a step returns, so an update
  // that was cut off in between leaves what the step made in place under
  // the old number. Making it again would fail on every later launch.
  from1To2: (Migrator m, Schema2 schema) async {
    for (final table in <TableInfo<Table, Object?>>[
      schema.journalEntries,
      schema.journalChanges,
    ]) {
      if (!await _exists(m.database, 'table', table.actualTableName)) {
        await m.createTable(table);
      }
    }
  },
  from2To3: (Migrator m, Schema3 schema) async {
    for (final table in <TableInfo<Table, Object?>>[
      schema.workoutPlans,
      schema.workoutSessions,
      schema.workoutExercises,
      schema.workoutSets,
    ]) {
      if (!await _exists(m.database, 'table', table.actualTableName)) {
        await m.createTable(table);
      }
    }
    for (final index in <Index>[
      schema.workoutExercisesSession,
      schema.workoutExercisesMovement,
      schema.workoutSetsExercise,
    ]) {
      if (!await _exists(m.database, 'index', index.entityName)) {
        await m.createIndex(index);
      }
    }
  },
  // The sessions already in the file get the new column empty: they were
  // started without a mark and are not given one from the plan.
  from3To4: (Migrator m, Schema4 schema) async {
    final sessions = schema.workoutSessions;
    if (!await _hasColumn(
      m.database,
      sessions.actualTableName,
      sessions.supersetPlaces.name,
    )) {
      await m.addColumn(sessions, sessions.supersetPlaces);
    }
  },
  // Every event already in the file gets its chain length from the events
  // of its own box (S4a slice 3). Before this version every event was a
  // tap on this phone, and a tap was stored only when it changed its box,
  // so within one owner, date and item, in the order of the file's counter,
  // each event replaced the one before it. The links stored before this
  // version were not always set to that one (a completion could name none,
  // or a state shown before the last change): each event is linked to the
  // event before it in its box, and its chain length is one more than that
  // one's, so R2 gives every box the state the file already shows. The
  // file-wide counter is not copied: it counts every event, across all
  // boxes. Filling it again after a step that was cut off gives the same
  // numbers and links. That the links are put right first is the
  // maintainer's decision of 2026-12-26, choice A
  // (2026-12-16-fns-005-k102-links-from-before-version-5).
  from4To5: (Migrator m, Schema5 schema) async {
    final events = schema.completionEvents;
    if (!await _hasColumn(
      m.database,
      events.actualTableName,
      events.chainLength.name,
    )) {
      await m.addColumn(events, events.chainLength);
    }
    final rows = await m.database
        .customSelect(
          'SELECT id, owner_id, day, item, replaces_event_id '
          'FROM completion_events ORDER BY counter',
        )
        .get();
    // For each box, the last event seen and its chain length.
    final lastInBox = <String, (String, int)>{};
    final updates = <(String, int, String?)>[];
    for (final row in rows) {
      final id = row.read<String>('id');
      final box =
          '${row.read<String>('owner_id')}\u0000${row.read<String>('day')}'
          '\u0000${row.read<String>('item')}';
      final before = lastInBox[box];
      final chain = (before?.$2 ?? 0) + 1;
      updates.add((id, chain, before?.$1));
      lastInBox[box] = (id, chain);
    }
    for (final (id, chain, replaces) in updates) {
      await m.database.customUpdate(
        'UPDATE completion_events SET chain_length = ?, replaces_event_id = ? '
        'WHERE id = ?',
        variables: <Variable<Object>>[
          Variable<int>(chain),
          Variable<String>(replaces),
          Variable<String>(id),
        ],
      );
    }
  },
  // S4a slice 4 (schema version 6, after slice 3's version 5). Every event
  // already in the file is pending, and so is every workout already finished: they are sent at his first sign-in.
  // A workout in progress has no send state. Every plan already in the file
  // is marked as made by the app, since no screen changes a plan yet, with
  // nothing to send. The sessions table is made again without its key of
  // one session per owner per day; its rows, and the exercises that name
  // them, are kept as they are. Each part leaves alone what is already
  // there, so a step that was cut off finishes on the next launch.
  from5To6: (Migrator m, Schema6 schema) async {
    final events = schema.completionEvents;
    for (final column in <GeneratedColumn<Object>>[
      events.sendState,
      events.refusalReason,
    ]) {
      if (!await _hasColumn(m.database, events.actualTableName, column.name)) {
        await m.addColumn(events, column);
      }
    }
    final plans = schema.workoutPlans;
    for (final column in <GeneratedColumn<Object>>[
      plans.madeByApp,
      plans.sendState,
      plans.refusalReason,
      plans.latestChangeId,
    ]) {
      if (!await _hasColumn(m.database, plans.actualTableName, column.name)) {
        await m.addColumn(plans, column);
      }
    }
    final sessions = schema.workoutSessions;
    if (!await _hasColumn(
      m.database,
      sessions.actualTableName,
      sessions.sendState.name,
    )) {
      // Made again with the new columns and without the key; every row is
      // copied, its new columns empty.
      await m.alterTable(
        TableMigration(
          sessions,
          newColumns: [sessions.sendState, sessions.refusalReason],
        ),
      );
      await m.database.customStatement(
        "UPDATE workout_sessions SET send_state = 'pending' "
        'WHERE finished_at_utc_ms IS NOT NULL AND send_state IS NULL',
      );
    }
    // The index that takes the key's place, for the reads by owner and
    // day. After the rebuild, and on its own, so a step cut off between
    // the two still gets it on the next launch.
    if (!await _exists(
      m.database,
      'index',
      schema.workoutSessionsOwnerDay.entityName,
    )) {
      await m.createIndex(schema.workoutSessionsOwnerDay);
    }
  },
  from6To7: (Migrator m, Schema7 schema) async {
    final sets = schema.workoutSets;
    if (!await _hasColumn(
      m.database,
      sets.actualTableName,
      sets.isWarmUp.name,
    )) {
      await m.addColumn(sets, sets.isWarmUp);
    }
  },
  from7To8: (Migrator m, Schema8 schema) async {
    final notes = schema.liftNotes;
    if (!await _exists(m.database, 'table', notes.actualTableName)) {
      await m.createTable(notes);
    }
  },
);

/// Whether [table] in the database file already has a column of this
/// [name].
Future<bool> _hasColumn(
  GeneratedDatabase database,
  String table,
  String name,
) async {
  final found = await database
      .customSelect(
        'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
        variables: <Variable<Object>>[
          Variable<String>(table),
          Variable<String>(name),
        ],
      )
      .get();
  return found.isNotEmpty;
}

/// Whether the database file already holds a table or an index of this
/// [name]. [type] is `table` or `index`.
Future<bool> _exists(
  GeneratedDatabase database,
  String type,
  String name,
) async {
  final found = await database
      .customSelect(
        'SELECT 1 FROM sqlite_master WHERE type = ? AND name = ?',
        variables: <Variable<Object>>[
          Variable<String>(type),
          Variable<String>(name),
        ],
      )
      .get();
  return found.isNotEmpty;
}
