import 'dart:async';

import '../../../core/local_date.dart';
import '../domain/completion_event.dart';
import '../domain/rule_r2.dart';
import 'day_repository.dart';

/// The day's boxes held in memory only. Everything is gone when the app
/// closes.
///
/// Used where there is no SQLite file: the web preview (ADR-0005: web is a
/// development preview and must not claim to save) and widget tests. It
/// follows the same rules as the Drift store, through the same
/// [decideOutcome] and the same rule R2.
class MemoryDayRepository implements DayRepository {
  final List<CompletionEvent> _events = <CompletionEvent>[];
  final Map<String, int> _counters = <String, int>{};
  final Map<(String, LocalDate, String), ItemState> _states =
      <(String, LocalDate, String), ItemState>{};
  // Told at once, so each change is read as it is made and not after the next.
  final StreamController<void> _changes = StreamController<void>.broadcast(
    sync: true,
  );
  int _counter = 0;

  @override
  bool get durable => false;

  /// For tests only: takes away what every box shows, and no event, so a
  /// test can see which boxes the next arrival works out again.
  void forgetStatesForTest() => _states.clear();

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) =>
      _watch(() => _record(ownerId, day));

  @override
  Future<DayRecord> readDay(String ownerId, LocalDate day) async =>
      _record(ownerId, day);

  @override
  Stream<Map<LocalDate, Set<String>>> watchDoneByDay(String ownerId) =>
      _watch(() => _doneByDay(ownerId));

  CompletionEvent? _held(String id) {
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  @override
  Future<RecordOutcome> record(
    CompletionEvent event, {
    bool alsoInState = false,
  }) async {
    checkEventId(event.id);
    final key = (event.ownerId, event.day, event.item);
    final current = _states[key];
    final outcome = decideOutcome(
      event: event,
      idAlreadyStored: _held(event.id) != null,
      current: current,
      alsoInState: alsoInState,
    );
    if (outcome != RecordOutcome.applied) return outcome;
    // An id an event already held names as replaced is not new here (see
    // the Drift store).
    if (_events.any((held) => held.replacesEventId == event.id)) {
      return RecordOutcome.idNamed;
    }

    // The event that sets the box at the moment of the write, whatever the
    // tap was prepared against: a tap prepared against an older state
    // still replaces the winner, and so always takes effect.
    // A box that is done already and finished again ([DayRepository.record]'s
    // alsoInState) has nothing to replace: the event starts its own chain.
    final replaces = (current?.done ?? false) == event.done
        ? null
        : current?.latestEventId;
    final previous = replaces == null ? null : _held(replaces);
    _store(
      event.withChain(
        chainLength: (previous?.chainLength ?? 0) + 1,
        replacesEventId: replaces,
      ),
    );
    _settle(<String>{event.id});
    _changes.add(null);
    return RecordOutcome.applied;
  }

  @override
  Future<int> storeArrived(
    String ownerId,
    List<CompletionEvent> arrived,
  ) async {
    // One copy of the batch is checked and stored: a change the caller
    // makes to its own list meanwhile reaches neither.
    final events = List<CompletionEvent>.unmodifiable(arrived);
    // Checked before anything is stored: a batch of another owner's events
    // never reaches this owner's store.
    for (final event in events) {
      if (event.ownerId != ownerId) {
        throw ArgumentError.value(event.id, 'events', 'is not $ownerId\'s');
      }
    }
    final stored = <String>{};
    final toStore = <CompletionEvent>[];
    for (final event in events) {
      // An id already held, or of any other form than a lowercase UUID,
      // changes nothing (R2).
      if (!isEventId(event.id) ||
          _held(event.id) != null ||
          stored.contains(event.id)) {
        continue;
      }
      // Checked for the whole batch before anything is stored, so a batch
      // is stored whole or not at all, as in the Drift store.
      if (event.chainLength == null) {
        throw ArgumentError.value(event.id, 'events', 'has no chain length');
      }
      stored.add(event.id);
      toStore.add(event);
    }
    toStore.forEach(_store);
    if (stored.isNotEmpty) {
      _settle(stored);
      _changes.add(null);
    }
    return stored.length;
  }

  void _store(CompletionEvent event) {
    _events.add(event);
    _counters[event.id] = ++_counter;
  }

  /// Works out again the boxes whose events may have changed standing now
  /// that [arrived] are held, and writes their day state.
  void _settle(Set<String> arrived) {
    final boxes = <(String, LocalDate, String)>{
      for (final event in _events)
        if (arrived.contains(event.id) ||
            (event.replacesEventId != null &&
                arrived.contains(event.replacesEventId)))
          (event.ownerId, event.day, event.item),
    };
    for (final box in boxes) {
      final boxEvents = <CompletionEvent>[
        for (final event in _events)
          if ((event.ownerId, event.day, event.item) == box) event,
      ];
      final winner = winnerOf(boxEvents, standingsOf(boxEvents, _held));
      if (winner == null) {
        _states.remove(box);
      } else {
        _states[box] = ItemState(
          done: winner.done,
          latestEventId: winner.id,
          latestCounter: _counters[winner.id]!,
        );
      }
    }
  }

  @override
  Future<List<CompletionEvent>> eventsFor(
    String ownerId,
    LocalDate day,
    String item,
  ) async => <CompletionEvent>[
    for (final event in _events)
      if (event.ownerId == ownerId && event.day == day && event.item == item)
        event,
  ];

  /// The current value at once, then again after every change.
  Stream<T> _watch<T>(T Function() read) {
    return Stream<T>.multi((controller) {
      controller.add(read());
      final changes = _changes.stream.listen((_) => controller.add(read()));
      controller.onCancel = changes.cancel;
    });
  }

  DayRecord _record(String ownerId, LocalDate day) => DayRecord(
    ownerId: ownerId,
    day: day,
    items: <String, ItemState>{
      for (final entry in _states.entries)
        if (entry.key.$1 == ownerId && entry.key.$2 == day)
          entry.key.$3: entry.value,
    },
  );

  Map<LocalDate, Set<String>> _doneByDay(String ownerId) {
    final byDay = <LocalDate, Set<String>>{};
    for (final entry in _states.entries) {
      if (entry.key.$1 == ownerId && entry.value.done) {
        byDay.putIfAbsent(entry.key.$2, () => <String>{}).add(entry.key.$3);
      }
    }
    return byDay;
  }
}
