/// Rule R2: which of a box's events counts, worked out on the phone from
/// the events it holds and nothing else (the maintainer's choice of
/// 2026-11-19, record `2026-11-19-r2-which-unreplaced-completion-event-wins`;
/// written out in `docs/reviews/2026-11-10-prototype-to-flutter/
/// 07-ARCHITECTURE.md`, "Which unreplaced event wins"; FNS-005, "Day state is
/// worked out on each device").
///
/// Plain Dart: both stores of the day's boxes use it, so the rule exists
/// once, and two phones that hold the same events show the same boxes.
library;

import 'completion_event.dart';

/// Where one held event stands under R2.
enum EventStanding {
  /// It counts: for the day state, and it supersedes the event it replaces.
  confirmed,

  /// It waits for an event further up its chain that is not held yet. It
  /// counts for nothing until that event arrives; it is never wrong for that
  /// reason alone.
  provisional,

  /// It is kept for the record and counts for nothing: a check of its own
  /// failed (its id, a first event's length or target, naming itself), or a
  /// check between two held events, or an event further up its chain is
  /// rejected.
  rejected,
}

/// A lowercase UUID, as the phone makes event ids.
final RegExp _lowercaseUuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Whether [id] has the only form an event id may have.
bool isEventId(String id) => _lowercaseUuid.hasMatch(id);

/// Throws if [id] could not be an event's. A store checks a tap of this
/// phone with it: such a tap would be kept and never count, so it must not
/// be called saved.
void checkEventId(String id) {
  if (!isEventId(id)) {
    throw ArgumentError.value(id, 'id', 'is not a lowercase UUID');
  }
}

/// The standing of each of [events] under R2. [held] finds any event the
/// phone holds by its id, of any box, or null if it holds none with that id.
///
/// Every event of [events] must carry its chain length.
Map<String, EventStanding> standingsOf(
  Iterable<CompletionEvent> events,
  CompletionEvent? Function(String id) held,
) {
  final standings = <String, EventStanding>{};
  for (final start in events) {
    if (standings.containsKey(start.id)) continue;
    // Followed up its chain one link at a time, with no recursion, so a
    // chain of any length is judged: each event's own checks against the
    // event it replaces come first, then the standing of that event.
    final path = <CompletionEvent>[];
    final onPath = <String>{};
    EventStanding? reached;
    var event = start;
    while (true) {
      final known = standings[event.id];
      if (known != null) {
        reached = known;
        break;
      }
      // An event met again while its chain is being followed is on a loop
      // of links: every event on it is rejected.
      if (!onPath.add(event.id)) {
        reached = EventStanding.rejected;
        break;
      }
      path.add(event);
      final (own, previous) = _ownStanding(event, held);
      if (own != null) {
        reached = own;
        // This event's own standing is final; the ones below it take it.
        standings[event.id] = own;
        path.removeLast();
        break;
      }
      event = previous!;
    }
    for (final below in path.reversed) {
      standings[below.id] = reached;
    }
  }
  return <String, EventStanding>{
    for (final event in events) event.id: standings[event.id]!,
  };
}

/// [event]'s standing where its own checks settle it, with null for the
/// event it replaces; or null with that held event, whose standing [event]
/// then takes.
(EventStanding?, CompletionEvent?) _ownStanding(
  CompletionEvent event,
  CompletionEvent? Function(String id) held,
) {
  final chain = event.chainLength;
  if (chain == null) {
    throw ArgumentError.value(event.id, 'event', 'has no chain length');
  }
  // An event's own id is a lowercase UUID, or it is rejected whatever else
  // is right about it. An event from elsewhere with any other id is not even
  // stored (`DayRepository.storeArrived`).
  if (!isEventId(event.id)) return (EventStanding.rejected, null);
  final replaces = event.replacesEventId;
  if (replaces == null) {
    // A first event: chain length 1, and it asks for done.
    return (
      chain == 1 && event.done
          ? EventStanding.confirmed
          : EventStanding.rejected,
      null,
    );
  }
  if (replaces == event.id) return (EventStanding.rejected, null);
  final previous = held(replaces);
  // Waiting, not wrong: the event it replaces has not arrived.
  if (previous == null) return (EventStanding.provisional, null);
  // It names a held event of another owner, date or item (H4: that event
  // may arrive after it, which is why the check waits for it).
  if (previous.ownerId != event.ownerId ||
      previous.day != event.day ||
      previous.item != event.item) {
    return (EventStanding.rejected, null);
  }
  // The checks between two held events come before anything further up.
  if (previous.chainLength == null ||
      chain != previous.chainLength! + 1 ||
      event.done == previous.done) {
    return (EventStanding.rejected, null);
  }
  return (null, previous);
}

/// The event that sets one box: among the box's confirmed events that no
/// confirmed event names as replaced, the one with the longest chain, and
/// of those the one whose id sorts last, comparing the ids as text. Null
/// when the box has no confirmed event: it is not done.
///
/// [boxEvents] are the held events of one owner, date and item; [standings]
/// must hold the standing of each.
CompletionEvent? winnerOf(
  Iterable<CompletionEvent> boxEvents,
  Map<String, EventStanding> standings,
) {
  final confirmed = <CompletionEvent>[
    for (final event in boxEvents)
      if (standings[event.id] == EventStanding.confirmed) event,
  ];
  final superseded = <String>{
    for (final event in confirmed)
      if (event.replacesEventId != null) event.replacesEventId!,
  };
  CompletionEvent? winner;
  for (final event in confirmed) {
    if (superseded.contains(event.id)) continue;
    if (winner == null ||
        event.chainLength! > winner.chainLength! ||
        (event.chainLength == winner.chainLength &&
            event.id.compareTo(winner.id) > 0)) {
      winner = event;
    }
  }
  return winner;
}
