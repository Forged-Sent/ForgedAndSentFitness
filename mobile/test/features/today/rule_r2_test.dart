import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/rule_r2.dart';

/// Rule R2, as `07-ARCHITECTURE.md` writes it out under "Which unreplaced
/// event wins", and FNS-005 under "Day state is worked out on each device"
/// (P19, slice 3).
const LocalDate dec10 = LocalDate(2026, 12, 10);

String id(String short) => '00000000-0000-4000-8000-${short.padLeft(12, '0')}';

CompletionEvent ev(
  String short,
  int chain,
  bool done, {
  String? replaces,
  String item = DayItems.devotional,
  LocalDate day = dec10,
  String owner = 'u1',
  bool rawId = false,
}) => CompletionEvent(
  id: rawId ? short : id(short),
  ownerId: owner,
  day: day,
  item: item,
  done: done,
  tappedAtUtc: DateTime.utc(2026, 12, 10, 12),
  utcOffset: Duration.zero,
  replacesEventId: replaces == null ? null : id(replaces),
  chainLength: chain,
);

Map<String, EventStanding> judge(List<CompletionEvent> events) {
  final byId = {for (final e in events) e.id: e};
  return standingsOf(events, (String i) => byId[i]);
}

EventStanding standingOf(List<CompletionEvent> events, String short) =>
    judge(events)[id(short)]!;

CompletionEvent? winner(List<CompletionEvent> events) =>
    winnerOf(events, judge(events));

void main() {
  group('the three states', () {
    test('a first event: chain 1 asking for done is confirmed; any other '
        'first event is rejected', () {
      expect(standingOf([ev('a', 1, true)], 'a'), EventStanding.confirmed);
      expect(standingOf([ev('a', 2, true)], 'a'), EventStanding.rejected);
      expect(standingOf([ev('a', 1, false)], 'a'), EventStanding.rejected);
    });

    test(
      'an event that replaces a confirmed one, one longer, asking for the '
      'opposite, is confirmed; a wrong length or the same ask is rejected',
      () {
        final a = ev('a', 1, true);
        expect(
          standingOf([a, ev('b', 2, false, replaces: 'a')], 'b'),
          EventStanding.confirmed,
        );
        expect(
          standingOf([a, ev('b', 5, false, replaces: 'a')], 'b'),
          EventStanding.rejected,
        );
        expect(
          standingOf([a, ev('b', 2, true, replaces: 'a')], 'b'),
          EventStanding.rejected,
        );
      },
    );

    test('an event before the one it replaces is provisional, never '
        'rejected for that alone; when the missing one is held it is '
        'confirmed', () {
      final b = ev('b', 2, false, replaces: 'a');
      expect(standingOf([b], 'b'), EventStanding.provisional);
      expect(standingOf([ev('a', 1, true), b], 'b'), EventStanding.confirmed);
    });

    test('an event that replaces a held provisional one is rejected for a '
        'wrong length or the same ask, before anything further up', () {
      final b = ev('b', 2, false, replaces: 'a');
      expect(
        standingOf([b, ev('c', 5, true, replaces: 'b')], 'c'),
        EventStanding.rejected,
      );
      expect(
        standingOf([b, ev('c', 3, false, replaces: 'b')], 'c'),
        EventStanding.rejected,
      );
      expect(
        standingOf([b, ev('c', 3, true, replaces: 'b')], 'c'),
        EventStanding.provisional,
      );
    });

    test('a rejected event rejects every event that replaces it', () {
      final events = [
        ev('a', 1, true),
        ev('b', 5, false, replaces: 'a'),
        ev('c', 6, true, replaces: 'b'),
      ];
      expect(standingOf(events, 'b'), EventStanding.rejected);
      expect(standingOf(events, 'c'), EventStanding.rejected);
      // A is not superseded: A wins, done.
      expect(winner(events)!.id, id('a'));
    });

    test('an event that names itself, or is on a loop of links, is '
        'rejected', () {
      expect(
        standingOf([ev('a', 2, false, replaces: 'a')], 'a'),
        EventStanding.rejected,
      );
      final loop = [
        ev('e', 2, false, replaces: 'f'),
        ev('f', 3, true, replaces: 'e'),
      ];
      for (final events in [loop, loop.reversed.toList()]) {
        expect(standingOf(events, 'e'), EventStanding.rejected);
        expect(standingOf(events, 'f'), EventStanding.rejected);
        expect(winner(events), isNull);
      }
      // Judged one at a time too, each with only its own first link.
      for (final only in loop) {
        expect(
          standingOf([only], only == loop.first ? 'e' : 'f'),
          EventStanding.provisional,
        );
      }
    });

    test('an event that names a held event of another date, item or owner '
        'is rejected (H4)', () {
      final other = ev('a', 1, true, day: const LocalDate(2026, 12, 9));
      expect(
        standingOf([other, ev('b', 2, false, replaces: 'a')], 'b'),
        EventStanding.rejected,
      );
      final workout = ev('a', 1, true, item: DayItems.workout);
      expect(
        standingOf([workout, ev('b', 2, false, replaces: 'a')], 'b'),
        EventStanding.rejected,
      );
      final otherOwner = ev('a', 1, true, owner: 'u2');
      expect(
        standingOf([otherOwner, ev('b', 2, false, replaces: 'a')], 'b'),
        EventStanding.rejected,
      );
    });

    test('the event ids are a lowercase UUID form', () {
      expect(isEventId(id('a')), isTrue);
      expect(isEventId(id('a').toUpperCase()), isFalse);
      expect(isEventId('e1'), isFalse);
      // What the phone makes for its own taps always has it.
      for (var i = 0; i < 1000; i++) {
        expect(isEventId(newEventId()), isTrue);
      }
      expect(isEventId(id('a').replaceAll('-', '')), isFalse);
    });

    test('an event whose own id is not a lowercase UUID is rejected, right '
        'as the rest of it is, and so is one that replaces it', () {
      for (final bad in <String>['e1', id('a').toUpperCase()]) {
        final first = ev(bad, 1, true, rawId: true);
        final next = CompletionEvent(
          id: id('b'),
          ownerId: first.ownerId,
          day: first.day,
          item: first.item,
          done: false,
          tappedAtUtc: first.tappedAtUtc,
          utcOffset: Duration.zero,
          replacesEventId: bad,
          chainLength: 2,
        );
        final standings = judge([first, next]);
        expect(standings[bad], EventStanding.rejected);
        expect(standings[id('b')], EventStanding.rejected);
        expect(winner([first, next]), isNull);
        // Beside a sound event of the same box, it changes nothing.
        expect(winner([ev('a', 1, true), first])!.id, id('a'));
      }
    });
  });

  group('the winner', () {
    test('no confirmed event: nothing wins, the box is not done', () {
      expect(winner([ev('b', 2, false, replaces: 'a')]), isNull);
    });

    test('the longest unreplaced chain wins', () {
      final events = [
        ev('a', 1, true),
        ev('b', 2, false, replaces: 'a'),
        ev('c', 3, true, replaces: 'b'),
      ];
      expect(winner(events)!.id, id('c'));
      expect(winner(events)!.done, isTrue);
    });

    test('two phones that tapped without seeing each other: the longer '
        'chain wins, whichever arrived first', () {
      final a = ev('a', 1, true);
      // Phone 1 undid; phone 2 undid and checked again.
      final one = ev('b', 2, false, replaces: 'a');
      final two1 = ev('c', 2, false, replaces: 'a');
      final two2 = ev('d', 3, true, replaces: 'c');
      expect(winner([a, one, two1, two2])!.id, id('d'));
      expect(winner([two2, two1, one, a])!.id, id('d'));
    });

    test('a tie on chain length goes to the id that sorts last, and both '
        'ask for the same thing', () {
      final events = [
        ev('a', 1, true),
        ev('b', 2, false, replaces: 'a'),
        ev('f', 2, false, replaces: 'a'),
      ];
      expect(winner(events)!.id, id('f'));
      expect(winner(events.reversed.toList())!.id, id('f'));
      expect(winner(events)!.done, isFalse);
    });

    test('two first events of one box: the one whose id sorts last wins, on '
        'every phone', () {
      final events = [ev('a', 1, true), ev('b', 1, true)];
      expect(winner(events)!.id, id('b'));
      expect(winner(events.reversed.toList())!.id, id('b'));
    });
  });
}
