import 'package:drift/drift.dart';

import '../../../core/local_date.dart';
import '../../../core/send_state.dart';
import '../../../storage/app_database.dart';
import '../domain/completion_event.dart';
import '../domain/rule_r2.dart';
import 'day_repository.dart';

/// The day's boxes in the member's SQLite file, through Drift.
///
/// An event and the day state it produces are written in one transaction,
/// so the app can never show a box as checked without the event that
/// checked it, or the reverse.
class DriftDayRepository implements DayRepository {
  DriftDayRepository(this._db);

  final AppDatabase _db;

  @override
  bool get durable => true;

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) {
    final query = _db.select(_db.dayStates)
      ..where((t) => t.ownerId.equals(ownerId) & t.day.equals(day.iso));
    return query.watch().map(
      (rows) => DayRecord(
        ownerId: ownerId,
        day: day,
        items: <String, ItemState>{
          for (final row in rows) row.item: _state(row),
        },
      ),
    );
  }

  @override
  Future<DayRecord> readDay(String ownerId, LocalDate day) async {
    final query = _db.select(_db.dayStates)
      ..where((t) => t.ownerId.equals(ownerId) & t.day.equals(day.iso));
    return DayRecord(
      ownerId: ownerId,
      day: day,
      items: <String, ItemState>{
        for (final row in await query.get()) row.item: _state(row),
      },
    );
  }

  @override
  Stream<Map<LocalDate, Set<String>>> watchDoneByDay(String ownerId) {
    final query = _db.select(_db.dayStates)
      ..where((t) => t.ownerId.equals(ownerId) & t.done.equals(true));
    return query.watch().map((rows) {
      final byDay = <LocalDate, Set<String>>{};
      for (final row in rows) {
        byDay.putIfAbsent(LocalDate.parse(row.day), () => <String>{})
          ..add(row.item);
      }
      return byDay;
    });
  }

  @override
  Future<RecordOutcome> record(
    CompletionEvent event, {
    bool alsoInState = false,
  }) async {
    checkEventId(event.id);
    return _db.transaction(() async {
      final stored = await _row(event.id);
      final current = await _stateRow(event.ownerId, event.day, event.item);

      final outcome = decideOutcome(
        event: event,
        idAlreadyStored: stored != null,
        current: current == null ? null : _state(current),
        alsoInState: alsoInState,
      );
      if (outcome != RecordOutcome.applied) return outcome;
      // An id an event already held names as replaced is not new here: a
      // tap with it could be superseded at once and not take effect. The
      // phone makes each id afresh, so this is never a tap of its own.
      final named =
          await (_db.select(_db.completionEvents)
                ..where((t) => t.replacesEventId.equals(event.id))
                ..limit(1))
              .getSingleOrNull();
      if (named != null) return RecordOutcome.idNamed;

      // The tap replaces the event that sets the box at the moment of this
      // write, whatever it was prepared against, and its chain is one
      // longer (rule R2), so it is the box's winner and always takes effect.
      // A box that is done already and finished again ([DayRepository.record]'s
      // alsoInState) has nothing to replace: the event starts its own chain.
      final replaces = (current?.done ?? false) == event.done
          ? null
          : current?.latestEventId;
      final previous = replaces == null ? null : await _row(replaces);
      await _insert(
        event.withChain(
          chainLength: (previous?.chainLength ?? 0) + 1,
          replacesEventId: replaces,
        ),
      );
      await _settle(<String>{event.id});
      return RecordOutcome.applied;
    });
  }

  @override
  Future<int> storeArrived(String ownerId, List<CompletionEvent> arrived) {
    // One copy of the batch is checked and stored: a change the caller
    // makes to its own list meanwhile reaches neither.
    final events = List<CompletionEvent>.unmodifiable(arrived);
    // Checked before anything is stored: a batch of another owner's events
    // never reaches this owner's file.
    for (final event in events) {
      if (event.ownerId != ownerId) {
        return Future<int>.error(
          ArgumentError.value(event.id, 'events', 'is not $ownerId\'s'),
        );
      }
    }
    return _db.transaction(() async {
      final stored = <String>{};
      for (final event in events) {
        // An id already held, or of any other form than a lowercase UUID,
        // changes nothing (R2).
        if (!isEventId(event.id) ||
            stored.contains(event.id) ||
            await _row(event.id) != null) {
          continue;
        }
        // The transaction is rolled back: the batch is stored whole or not
        // at all.
        if (event.chainLength == null) {
          throw ArgumentError.value(event.id, 'events', 'has no chain length');
        }
        // The server holds it: it is where the event came from.
        await _insert(event, sendState: SendState.uploaded);
        stored.add(event.id);
      }
      if (stored.isNotEmpty) await _settle(stored);
      return stored.length;
    });
  }

  Future<CompletionEventRow?> _row(String id) => (_db.select(
    _db.completionEvents,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Stores [event] at the next place in this database's order of events.
  /// SQLite runs one write transaction at a time, so two events cannot get
  /// the same place; the unique index would refuse it if they did.
  Future<void> _insert(
    CompletionEvent event, {
    SendState sendState = SendState.pending,
  }) async {
    final highest = _db.completionEvents.counter.max();
    final last = await (_db.selectOnly(
      _db.completionEvents,
    )..addColumns([highest])).map((row) => row.read(highest)).getSingle();
    await _db
        .into(_db.completionEvents)
        .insert(
          CompletionEventsCompanion.insert(
            id: event.id,
            ownerId: event.ownerId,
            day: event.day.iso,
            item: event.item,
            done: event.done,
            counter: (last ?? 0) + 1,
            tappedAtUtcMs: event.tappedAtUtc.millisecondsSinceEpoch,
            utcOffsetMinutes: event.utcOffset.inMinutes,
            replacesEventId: Value(event.replacesEventId),
            chainLength: Value(event.chainLength!),
            sendState: Value(sendState.name),
          ),
        );
  }

  /// Works out again, under rule R2, every box whose events may have
  /// changed standing now that [arrived] are held: the box of each, and the
  /// box of every held event that names one of them as replaced, whatever
  /// its owner, date or item (H4). Each box is worked out whole, from all of
  /// its events, so the answer is the one working out everything would
  /// give. Then its day state row is written, or removed if no event of it
  /// counts.
  Future<void> _settle(Set<String> arrived) async {
    final boxes = <(String, String, String)>{};
    // In parts, so that no query binds more values than SQLite allows,
    // however many events arrive at once.
    for (final ids in _parts(arrived.toList())) {
      final touched = await (_db.select(
        _db.completionEvents,
      )..where((t) => t.id.isIn(ids) | t.replacesEventId.isIn(ids))).get();
      for (final row in touched) {
        boxes.add((row.ownerId, row.day, row.item));
      }
    }
    for (final (ownerId, day, item) in boxes) {
      final rows =
          await (_db.select(_db.completionEvents)..where(
                (t) =>
                    t.ownerId.equals(ownerId) &
                    t.day.equals(day) &
                    t.item.equals(item),
              ))
              .get();
      final held = <String, CompletionEventRow>{
        for (final row in rows) row.id: row,
      };
      // The events outside the box that its events name, so that naming
      // one of them is seen as naming another box's event.
      final outside = <String>{
        for (final row in rows)
          if (row.replacesEventId != null &&
              !held.containsKey(row.replacesEventId))
            row.replacesEventId!,
      }.toList();
      for (final ids in _parts(outside)) {
        for (final row in await (_db.select(
          _db.completionEvents,
        )..where((t) => t.id.isIn(ids))).get()) {
          held[row.id] = row;
        }
      }
      final boxEvents = <CompletionEvent>[for (final row in rows) _event(row)];
      CompletionEvent? find(String id) {
        final row = held[id];
        return row == null ? null : _event(row);
      }

      final winner = winnerOf(boxEvents, standingsOf(boxEvents, find));
      if (winner == null) {
        await (_db.delete(_db.dayStates)..where(
              (t) =>
                  t.ownerId.equals(ownerId) &
                  t.day.equals(day) &
                  t.item.equals(item),
            ))
            .go();
      } else {
        await _db
            .into(_db.dayStates)
            .insertOnConflictUpdate(
              DayStatesCompanion.insert(
                ownerId: ownerId,
                day: day,
                item: item,
                done: winner.done,
                latestEventId: winner.id,
                latestCounter: held[winner.id]!.counter,
              ),
            );
      }
    }
  }

  /// [ids] in parts of at most 400: each part bound twice in one query stays
  /// well under SQLite's limit on bound values.
  static Iterable<List<String>> _parts(List<String> ids) sync* {
    for (var i = 0; i < ids.length; i += 400) {
      yield ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
    }
  }

  static CompletionEvent _event(CompletionEventRow row) => CompletionEvent(
    id: row.id,
    ownerId: row.ownerId,
    day: LocalDate.parse(row.day),
    item: row.item,
    done: row.done,
    // The instant and the offset come back as they were stored. Neither is
    // folded into the other.
    tappedAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.tappedAtUtcMs,
      isUtc: true,
    ),
    utcOffset: Duration(minutes: row.utcOffsetMinutes),
    replacesEventId: row.replacesEventId,
    chainLength: row.chainLength,
  );

  @override
  Future<List<CompletionEvent>> eventsFor(
    String ownerId,
    LocalDate day,
    String item,
  ) async {
    final query = _db.select(_db.completionEvents)
      ..where(
        (t) =>
            t.ownerId.equals(ownerId) &
            t.day.equals(day.iso) &
            t.item.equals(item),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.counter)]);
    return <CompletionEvent>[for (final row in await query.get()) _event(row)];
  }

  Future<DayStateRow?> _stateRow(String ownerId, LocalDate day, String item) {
    final query = _db.select(_db.dayStates)
      ..where(
        (t) =>
            t.ownerId.equals(ownerId) &
            t.day.equals(day.iso) &
            t.item.equals(item),
      );
    return query.getSingleOrNull();
  }

  static ItemState _state(DayStateRow row) => ItemState(
    done: row.done,
    latestEventId: row.latestEventId,
    latestCounter: row.latestCounter,
  );
}
