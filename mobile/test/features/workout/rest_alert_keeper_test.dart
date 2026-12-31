import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/workout/application/rest_alert_keeper.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';

import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show AskedOfAWeek, newSession;

/// The one thing the keeper reads from the workout store: the rests that
/// are running. A test sets them as the store would hold them.
class _Rests implements WorkoutRepository {
  Map<String, DateTime> ends = <String, DateTime>{};
  bool broken = false;
  int reads = 0;

  @override
  Future<Map<String, DateTime>> restEnds(String ownerId) async {
    reads++;
    if (broken) throw StateError('The test broke the store.');
    return <String, DateTime>{...ends};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final now = DateTime(2026, 11, 9, 18);
  final inTwoMinutes = now.toUtc().add(const Duration(seconds: 120));
  final squat = restAlertId('squat');
  final plank = restAlertId('plank');

  late TestClock clock;
  late FakeRestAlerts phone;
  late _Rests rests;
  late MemorySettingsRepository settings;

  RestAlertKeeper keeperOn({Duration Function()? clockAhead}) {
    final keeper = RestAlertKeeper(
      alerts: phone,
      workouts: rests,
      settings: settings,
      ownerId: 'local-test',
      clock: clock,
      clockAhead: clockAhead,
    );
    addTearDown(keeper.dispose);
    return keeper;
  }

  setUp(() {
    clock = TestClock(now);
    phone = FakeRestAlerts(permitted: true);
    rests = _Rests();
    settings = MemorySettingsRepository();
  });

  group('the number an alert is held under', () {
    test('is the same every time for one exercise, and fits the phone', () {
      // Written out: it must not change between two versions of the app,
      // or an alert set by the old one would not be found by the new.
      expect(restAlertId('squat'), 1707058401);
      expect(restAlertId(''), 0x811c9dc5 & 0x7fffffff);
      for (final id in <String>['squat', 'plank', 'e1', 'e2', 'ü', 'a' * 64]) {
        expect(restAlertId(id), inInclusiveRange(0, 0x7fffffff));
        expect(restAlertId(id), restAlertId(id));
      }
      // An id of the shape the app makes.
      expect(restAlertId('3f2c1a9e-7b4d-4c8e-9a1f-0d2e4b6a8c10'), 1706998287);
    });

    test('differs between exercises', () {
      final ids = <int>{for (var i = 0; i < 2000; i++) restAlertId('e$i')};
      expect(ids, hasLength(2000));
    });
  });

  group('a started rest (acceptance 1)', () {
    test('has the phone hold exactly one alert, for the stored end', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};

      await keeperOn().sync();

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(phone.shownIds, isEmpty);
    });

    test('asked for again and again, still one', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();

      await keeper.sync();
      await keeper.sync();
      await keeper.sync(mayAsk: true);

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(phone.asks, 0, reason: 'Allowed already: nothing to ask.');
    });

    test('moved to a new end, the one alert moves with it', () async {
      final keeper = keeperOn();
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeper.sync();

      final later = inTwoMinutes.add(const Duration(seconds: 15));
      rests.ends = <String, DateTime>{'squat': later};
      await keeper.sync();

      expect(phone.waitingAt, <int, DateTime>{squat: later});
      expect(phone.waitingFor, <int, DateTime>{squat: later});
      // The alert for the old end is wrong whatever happens next, so it
      // goes before the new one is set.
      expect(phone.calls, <String>[
        'schedule $squat',
        'take back $squat',
        'schedule $squat',
      ]);
    });

    test('every alert carries the stored end of its rest', () async {
      final later = inTwoMinutes.add(const Duration(seconds: 30));
      rests.ends = <String, DateTime>{'squat': inTwoMinutes, 'plank': later};

      await keeperOn(clockAhead: () => const Duration(days: 2)).sync();

      expect(phone.waitingFor, <int, DateTime>{
        squat: inTwoMinutes,
        plank: later,
      });
    });

    test('two exercises resting at once have one alert each', () async {
      final later = inTwoMinutes.add(const Duration(seconds: 30));
      rests.ends = <String, DateTime>{'squat': inTwoMinutes, 'plank': later};

      await keeperOn().sync();

      expect(phone.waitingAt, <int, DateTime>{
        squat: inTwoMinutes,
        plank: later,
      });
    });

    test('the moment is the stored one, moved only by how far a test\'s '
        'clock is ahead of the phone\'s', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};

      await keeperOn(clockAhead: () => const Duration(days: 2)).sync();

      expect(phone.waitingAt, <int, DateTime>{
        squat: inTwoMinutes.subtract(const Duration(days: 2)),
      });
    });
  });

  group('a rest that ended another way (acceptance 2)', () {
    test('paused, put back or finished: the store no longer has it, and the '
        'waiting alert is taken back', () async {
      final keeper = keeperOn();
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeper.sync();

      rests.ends = <String, DateTime>{};
      await keeper.sync();

      expect(phone.waitingAt, isEmpty);
      expect(phone.calls.last, 'take back $squat');
    });

    test('an alert already shown is cleared too', () async {
      final keeper = keeperOn();
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeper.sync();
      phone.fire(squat);

      rests.ends = <String, DateTime>{};
      await keeper.sync();

      expect(phone.shownIds, isEmpty);
    });

    test('started again after it ran out: the old alert is cleared from the '
        'screen, and the new rest\'s alert is heard when its time '
        'comes', () async {
      final keeper = keeperOn();
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeper.sync();
      phone.fire(squat);
      expect(phone.heard, <int>[squat]);

      clock.time = now.add(const Duration(minutes: 4));
      final next = clock.time.toUtc().add(const Duration(seconds: 120));
      rests.ends = <String, DateTime>{'squat': next};
      await keeper.sync();

      expect(phone.shownAlerts, isEmpty);
      expect(phone.waitingFor, <int, DateTime>{squat: next});

      phone.fire(squat);
      expect(phone.heard, <int>[squat, squat]);
      expect(phone.shownAlerts, <Object>[(id: squat, endsAtUtc: next)]);
    });

    test('only that rest\'s alert goes', () async {
      final keeper = keeperOn();
      rests.ends = <String, DateTime>{
        'squat': inTwoMinutes,
        'plank': inTwoMinutes,
      };
      await keeper.sync();

      rests.ends = <String, DateTime>{'plank': inTwoMinutes};
      await keeper.sync();

      expect(phone.waitingAt.keys, <int>[plank]);
    });
  });

  group('asking (acceptance 3)', () {
    setUp(() => phone.permitted = false);

    test('nothing is asked unless he has just started a rest', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();

      await keeper.sync();

      expect(phone.asks, 0);
      expect(phone.waitingAt, isEmpty);
      expect(await settings.restAlertAsked(), isFalse);
      expect(await keeper.watchOff().first, isFalse);
    });

    test(
      'he is asked when he starts a rest; allowed, the alert is set',
      () async {
        rests.ends = <String, DateTime>{'squat': inTwoMinutes};
        final keeper = keeperOn();

        await keeper.sync(mayAsk: true);

        expect(phone.asks, 1);
        expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
        expect(await keeper.watchOff().first, isFalse);
      },
    );

    test('that he was asked is stored before the prompt is answered', () async {
      phone.prompt = Completer<void>();
      final keeper = keeperOn();

      final syncing = keeper.sync(mayAsk: true);
      await pumpEventQueue();
      expect(phone.asks, 1);
      expect(await settings.restAlertAsked(), isTrue);

      phone.prompt!.complete();
      await syncing;
    });

    test('refused: nothing is scheduled and he is never asked again', () async {
      phone.answer = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();

      await keeper.sync(mayAsk: true);
      expect(phone.asks, 1);
      expect(phone.calls, isEmpty);
      expect(await keeper.watchOff().first, isTrue);
      expect(await keeper.watchLate().first, isFalse);

      await keeper.sync(mayAsk: true);
      await keeper.sync(mayAsk: true);
      expect(phone.asks, 1);
      expect(phone.calls, isEmpty);

      // Nor after the app was killed and started again.
      final relaunched = keeperOn();
      await relaunched.sync();
      await relaunched.sync(mayAsk: true);
      expect(phone.asks, 1);
      expect(phone.calls, isEmpty);
      expect(await relaunched.watchOff().first, isTrue);
    });

    test(
      'a rest started while the prompt is open is alerted once he allows',
      () async {
        phone.prompt = Completer<void>();
        final keeper = keeperOn();

        final syncing = keeper.sync(mayAsk: true);
        await pumpEventQueue();
        rests.ends = <String, DateTime>{'squat': inTwoMinutes};
        phone.prompt!.complete();
        await syncing;

        expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      },
    );

    test('if he turns notifications on in the phone\'s settings later, the '
        'running rest gets its alert and the page stops saying off', () async {
      phone.answer = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync(mayAsk: true);
      final off = <bool>[];
      final listening = keeper.watchOff().listen(off.add);
      addTearDown(listening.cancel);

      phone.permitted = true;
      await keeper.sync();
      await pumpEventQueue();

      expect(phone.asks, 1);
      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(off, <bool>[true, false]);
    });

    test('if he turns them off later, what the phone held is taken back and '
        'the page says so, without asking', () async {
      phone.permitted = true;
      await settings.markRestAlertAsked();
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      expect(phone.waitingAt, hasLength(1));

      phone.permitted = false;
      await keeper.sync(mayAsk: true);

      expect(phone.asks, 0);
      expect(phone.waitingAt, isEmpty);
      expect(await keeper.watchOff().first, isTrue);
    });
  });

  group('after the app was killed during a rest (acceptance 4)', () {
    test('the phone kept the alert: still one, at the stored end', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();

      // A new keeper remembers nothing: all it has is the store and the
      // phone.
      clock.time = now.add(const Duration(seconds: 50));
      await keeperOn().sync();

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(phone.shownIds, isEmpty);
    });

    test('the phone dropped the alarm when the app was stopped, though the '
        'adapter still lists it: it is set again, once', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.dropAlarms();
      phone.calls.clear();

      clock.time = now.add(const Duration(seconds: 50));
      final relaunched = keeperOn();
      await relaunched.sync();
      await relaunched.sync();

      expect(phone.calls, <String>['schedule $squat']);
      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
    });

    test('a new keeper sets the alert the phone still holds once more; a '
        'phone that takes no new alert then keeps the one it held, and '
        'he is alerted once', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.calls.clear();

      // Relaunched. The phone refuses every new alarm from here on.
      phone.scheduleFails = true;
      clock.time = now.add(const Duration(seconds: 50));
      final relaunched = keeperOn();
      await relaunched.sync();
      await relaunched.sync();

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(phone.waitingFor, <int, DateTime>{squat: inTwoMinutes});
      expect(phone.calls.toSet(), <String>{'schedule $squat'});

      // The alarm the phone kept goes off at the end. The keeper adds
      // nothing to it.
      phone.fire(squat);
      clock.time = now.add(const Duration(seconds: 125));
      await relaunched.sync();
      expect(phone.heard, <int>[squat]);
      expect(phone.calls.where((call) => call.startsWith('show')), isEmpty);
    });

    test('relaunched just before the end, and the phone\'s alarm goes off '
        'while the new keeper is reading: nothing is set again, and he '
        'hears it once', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.calls.clear();

      clock.time = now.add(const Duration(seconds: 119, milliseconds: 600));
      phone.afterWaitingRead = () => phone.fire(squat);
      final relaunched = keeperOn();
      await relaunched.sync();

      expect(phone.calls, isEmpty);
      expect(phone.waitingAt, isEmpty);
      expect(phone.heard, <int>[squat]);

      clock.time = now.add(const Duration(seconds: 123));
      await relaunched.sync();
      expect(phone.calls, isEmpty);
      expect(phone.heard, <int>[squat]);
    });

    test('relaunched just before the end, and the alarm goes off after the '
        'new keeper has read everything: the alert it then sets again is '
        'the same alert, and he hears it once', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.calls.clear();

      clock.time = now.add(const Duration(seconds: 119, milliseconds: 600));
      phone.beforeNextCall = () => phone.fire(squat);
      final relaunched = keeperOn();
      await relaunched.sync();
      expect(phone.calls, <String>['schedule $squat']);
      expect(phone.heard, <int>[squat]);

      // The alarm set again goes off as well: the same number and end.
      phone.fire(squat);
      clock.time = now.add(const Duration(seconds: 123));
      await relaunched.sync();

      expect(phone.heard, <int>[squat]);
      expect(phone.shownAlerts, <Object>[(id: squat, endsAtUtc: inTwoMinutes)]);
      expect(phone.waitingAt, isEmpty);
    });

    test('relaunched after the rest ended and the phone alerted: the alert '
        'is left as it is, and he is not alerted a second time', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.fire(squat);
      phone.calls.clear();

      clock.time = now.add(const Duration(minutes: 5));
      await keeperOn().sync();

      expect(phone.calls, isEmpty);
      expect(phone.shownIds, <int>{squat});
    });

    test('relaunched after the rest ended and he cleared the alert: nothing '
        'comes back', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.fire(squat);
      phone.swipeAway();
      phone.calls.clear();

      clock.time = now.add(const Duration(minutes: 5));
      await keeperOn().sync();

      expect(phone.calls, isEmpty);
    });

    test('relaunched within a minute of the end with the alert still '
        'waiting: he is alerted then, once', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.calls.clear();

      clock.time = now.add(const Duration(seconds: 180));
      await keeperOn().sync();
      await keeperOn().sync();

      expect(phone.calls, <String>['show $squat']);
      expect(phone.shownIds, <int>{squat});
      expect(phone.waitingAt, isEmpty);
    });

    test('relaunched long after the end with the alert still waiting (the '
        'phone was restarted and lost its alarm): the waiting alert is taken '
        'back and nothing is shown', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();
      phone.calls.clear();

      clock.time = now.add(const Duration(seconds: 181));
      await keeperOn().sync();

      expect(phone.calls, <String>['take back $squat']);
      expect(phone.shownIds, isEmpty);
      expect(phone.waitingAt, isEmpty);
    });

    test('the database file closed and opened again, the phone having '
        'lost its alarm: the one alert is set for the stored end', () async {
      final folder = await Directory.systemTemp.createTemp('fs-alert-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });
      final end = now.toUtc().add(const Duration(seconds: 150));

      final first = await openLocalStoreIn(folder, background: false);
      await first.workouts.seedSession(
        newSession('s1', now, owner: first.ownerId),
      );
      await first.workouts.setRest(
        's1-squat',
        baseSeconds: 150,
        endsAtUtc: end,
      );
      final before = RestAlertKeeper(
        alerts: phone,
        workouts: first.workouts,
        settings: first.settings,
        ownerId: first.ownerId,
        clock: clock,
      );
      await before.sync();
      expect(phone.waitingAt, <int, DateTime>{restAlertId('s1-squat'): end});
      before.dispose();
      await first.close();

      // Killed. A new process, the same file, and a phone that holds
      // nothing any more.
      phone = FakeRestAlerts(permitted: true);
      clock.time = now.add(const Duration(seconds: 40));
      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      final after = RestAlertKeeper(
        alerts: phone,
        workouts: reopened.workouts,
        settings: reopened.settings,
        ownerId: reopened.ownerId,
        clock: clock,
      );
      addTearDown(after.dispose);
      await after.sync();
      await after.sync();

      expect(phone.waitingAt, <int, DateTime>{restAlertId('s1-squat'): end});
      expect(phone.calls, <String>['schedule ${restAlertId('s1-squat')}']);
      expect(phone.shownIds, isEmpty);
    });

    test('refused, the database file closed and opened again: a rest '
        'started then asks nothing and sets nothing', () async {
      final folder = await Directory.systemTemp.createTemp('fs-alert-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });
      phone = FakeRestAlerts(answer: false);

      final first = await openLocalStoreIn(folder, background: false);
      await first.workouts.seedSession(
        newSession('s1', now, owner: first.ownerId),
      );
      await first.workouts.setRest(
        's1-squat',
        baseSeconds: 120,
        endsAtUtc: inTwoMinutes,
      );
      final before = RestAlertKeeper(
        alerts: phone,
        workouts: first.workouts,
        settings: first.settings,
        ownerId: first.ownerId,
        clock: clock,
      );
      await before.sync(mayAsk: true);
      expect(phone.asks, 1);
      before.dispose();
      await first.close();

      phone = FakeRestAlerts(answer: true);
      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      final after = RestAlertKeeper(
        alerts: phone,
        workouts: reopened.workouts,
        settings: reopened.settings,
        ownerId: reopened.ownerId,
        clock: clock,
      );
      addTearDown(after.dispose);
      await after.sync(mayAsk: true);

      expect(phone.asks, 0, reason: 'He was asked before the app was killed.');
      expect(phone.calls, isEmpty);
      expect(phone.waitingAt, isEmpty);
      expect(await after.watchOff().first, isTrue);
    });

    test('an alert the phone holds for a rest the store no longer has is '
        'taken back at launch', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();

      rests.ends = <String, DateTime>{};
      await keeperOn().sync();

      expect(phone.waitingAt, isEmpty);
    });
  });

  group('while the app is running', () {
    testWidgets('it wakes a moment after the stored end and, if the phone '
        'has not alerted yet, alerts then: once', (tester) async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      expect(phone.calls, <String>['schedule $squat']);

      // Just before the end nothing has happened.
      clock.time = now.add(const Duration(seconds: 119));
      await tester.pump(const Duration(seconds: 119));
      expect(phone.shownIds, isEmpty);

      clock.time = now.add(const Duration(seconds: 123));
      await tester.pump(const Duration(seconds: 4));
      expect(phone.shownIds, <int>{squat});
      expect(phone.waitingAt, isEmpty);
      expect(phone.calls.where((call) => call == 'show $squat'), hasLength(1));

      // And never again for that rest.
      clock.time = now.add(const Duration(minutes: 10));
      await tester.pump(const Duration(minutes: 10));
      await keeper.sync();
      expect(phone.calls.where((call) => call == 'show $squat'), hasLength(1));
    });

    testWidgets('if the phone alerted on time, it adds nothing', (
      tester,
    ) async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      await keeperOn().sync();

      clock.time = now.add(const Duration(seconds: 120));
      await tester.pump(const Duration(seconds: 120));
      phone.fire(squat);
      clock.time = now.add(const Duration(seconds: 125));
      await tester.pump(const Duration(seconds: 5));

      expect(phone.calls.where((call) => call.startsWith('show')), isEmpty);
      expect(phone.shownIds, <int>{squat});
    });

    testWidgets('a rest that was paused before its end wakes nothing', (
      tester,
    ) async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      rests.ends = <String, DateTime>{};
      await keeper.sync();
      final reads = rests.reads;

      clock.time = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(minutes: 5));

      expect(rests.reads, reads);
      expect(phone.shownIds, isEmpty);
    });

    testWidgets('once it is disposed of it wakes no more', (tester) async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      keeper.dispose();
      final reads = rests.reads;

      clock.time = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(minutes: 5));
      await keeper.sync();

      expect(rests.reads, reads);
    });
  });

  group('order and failure', () {
    test(
      'a later reading of the store is never undone by an earlier one',
      () async {
        phone.permitted = false;
        phone.prompt = Completer<void>();
        final keeper = keeperOn();
        rests.ends = <String, DateTime>{'squat': inTwoMinutes};

        // The first waits on the prompt; meanwhile he resets the timer.
        final first = keeper.sync(mayAsk: true);
        await pumpEventQueue();
        final second = keeper.sync();
        rests.ends = <String, DateTime>{};
        phone.prompt!.complete();
        await first;
        await second;
        await keeper.settled();

        expect(phone.waitingAt, isEmpty);
      },
    );

    test('an alert the phone already holds for the same end is not set '
        'again, so a phone that takes no new alert cannot lose it', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      phone.calls.clear();

      // He comes back to the app; the phone would refuse a new alarm now.
      phone.scheduleFails = true;
      await keeper.sync();
      await keeper.sync();

      expect(phone.calls, isEmpty);
      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
    });

    test(
      'an alert the phone no longer lists while it should wait is set again',
      () async {
        rests.ends = <String, DateTime>{'squat': inTwoMinutes};
        final keeper = keeperOn();
        await keeper.sync();

        phone.waitingAt.clear();
        phone.waitingFor.clear();
        await keeper.sync();

        expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      },
    );

    test('one alert the phone will not take does not stop the others, and '
        'is tried again', () async {
      final later = inTwoMinutes.add(const Duration(seconds: 30));
      // Two rests at once, and the phone refuses the first of them.
      rests.ends = <String, DateTime>{'squat': inTwoMinutes, 'plank': later};
      phone.refuses.add(squat);
      final keeper = keeperOn();

      await keeper.sync();

      expect(phone.calls, <String>['schedule $squat', 'schedule $plank']);
      expect(phone.waitingAt, <int, DateTime>{plank: later});

      phone.refuses.clear();
      phone.calls.clear();
      await keeper.sync();

      expect(phone.calls, <String>['schedule $squat']);
      expect(phone.waitingAt, <int, DateTime>{
        squat: inTwoMinutes,
        plank: later,
      });
    });

    testWidgets('an alert the phone would not take is given by the app when '
        'the rest is over: once', (tester) async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      phone.scheduleFails = true;
      await keeper.sync();
      expect(phone.waitingAt, isEmpty);
      expect(phone.shownIds, isEmpty);

      clock.time = now.add(const Duration(seconds: 123));
      await tester.pump(const Duration(seconds: 123));
      expect(phone.shownIds, <int>{squat});

      clock.time = now.add(const Duration(seconds: 140));
      await keeper.sync();
      expect(phone.calls.where((call) => call == 'show $squat'), hasLength(1));
    });

    test('the phone gives the alert between the keeper\'s two readings: '
        'the keeper does not give it a second time', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      phone.calls.clear();

      // The rest is over. The keeper reads what is waiting, and at that
      // moment the phone's alarm goes off.
      clock.time = now.add(const Duration(seconds: 121));
      phone.afterWaitingRead = () => phone.fire(squat);
      await keeper.sync();

      expect(phone.calls, isEmpty);
      expect(phone.shownIds, <int>{squat});
      expect(phone.heard, <int>[squat]);
    });

    test('the phone gives the alert after the keeper has read everything '
        'and before the keeper gives it: it is the same alert, and he '
        'hears it once', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      phone.calls.clear();

      // The rest is over and the alert still waits, so the keeper gives
      // it. At that moment the phone's late alarm goes off.
      clock.time = now.add(const Duration(seconds: 121));
      phone.beforeNextCall = () => phone.fire(squat);
      await keeper.sync();

      expect(phone.calls, <String>['show $squat']);
      expect(phone.heard, <int>[squat]);
      expect(phone.shownAlerts, <Object>[(id: squat, endsAtUtc: inTwoMinutes)]);
      expect(phone.waitingAt, isEmpty);
    });

    test('the alert the keeper gave is still on the screen when it looks '
        'again: nothing more is given', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();

      clock.time = now.add(const Duration(seconds: 121));
      await keeper.sync();
      await keeper.sync();
      await keeperOn().sync();

      expect(phone.heard, <int>[squat]);
    });

    test('a phone that cannot be reached breaks nothing, and the next try '
        'puts things right', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      phone.broken = true;

      await keeper.sync();
      expect(phone.waitingAt, isEmpty);

      phone.broken = false;
      await keeper.sync();
      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
    });

    test('a store that cannot be read leaves the phone as it is', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();

      rests.broken = true;
      await keeper.sync();

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
    });

    test(
      'where the platform has no alerts, nothing is read, asked or set',
      () async {
        phone = FakeRestAlerts(supported: false);
        rests.ends = <String, DateTime>{'squat': inTwoMinutes};
        final keeper = keeperOn();

        await keeper.sync(mayAsk: true);

        expect(phone.asks, 0);
        expect(phone.calls, isEmpty);
        expect(rests.reads, 0);
        expect(await settings.restAlertAsked(), isFalse);
        expect(await keeper.watchOff().first, isFalse);
        expect(await keeper.watchLate().first, isFalse);
      },
    );
  });

  group('on time or late (the maintainer\'s decision of 2026-11-29)', () {
    test('a phone that gives alerts on time: nothing is said', () async {
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();

      await keeper.sync(mayAsk: true);

      expect(phone.waitingExact, <int, bool>{squat: true});
      expect(await keeper.watchLate().first, isFalse);
      expect(phone.settingOpened, 0);
    });

    test('a phone that does not: the alert is set all the same, the page is '
        'to say it may come late, and nothing opens the phone\'s '
        'setting', () async {
      phone.exact = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();

      await keeper.sync(mayAsk: true);
      await keeper.sync();

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(phone.waitingExact, <int, bool>{squat: false});
      expect(await keeper.watchLate().first, isTrue);
      expect(await keeper.watchOff().first, isFalse);
      expect(phone.settingOpened, 0);
      expect(phone.asks, 0);
    });

    test('he opens the setting from the page and allows it: the waiting '
        'alert is set again, on time, and the page stops saying '
        'late', () async {
      phone.exact = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      final late = <bool>[];
      final listening = keeper.watchLate().listen(late.add);
      addTearDown(listening.cancel);
      phone.calls.clear();

      await keeper.openOnTimeSetting();
      await pumpEventQueue();

      expect(phone.settingOpened, 1);
      expect(phone.calls, <String>['schedule $squat']);
      expect(phone.waitingExact, <int, bool>{squat: true});
      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
      expect(late, <bool>[true, false]);
    });

    test('he opens the setting and leaves it off: everything stays as it '
        'was', () async {
      phone.exact = false;
      phone.exactAnswer = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();
      phone.calls.clear();

      await keeper.openOnTimeSetting();

      expect(phone.settingOpened, 1);
      expect(phone.calls, isEmpty);
      expect(phone.waitingExact, <int, bool>{squat: false});
      expect(await keeper.watchLate().first, isTrue);
    });

    test('he allows it in the phone\'s settings by himself: the next look '
        'sets the waiting alert again, on time', () async {
      phone.exact = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();

      phone.exact = true;
      await keeper.sync();

      expect(phone.waitingExact, <int, bool>{squat: true});
      expect(await keeper.watchLate().first, isFalse);
    });

    test('a setting that will not open breaks nothing', () async {
      phone.exact = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();
      await keeper.sync();

      phone.broken = true;
      await keeper.openOnTimeSetting();
      phone.broken = false;
      await keeper.sync();

      expect(phone.waitingAt, <int, DateTime>{squat: inTwoMinutes});
    });

    test('notifications refused: it says off, never late', () async {
      phone.permitted = false;
      phone.answer = false;
      phone.exact = false;
      rests.ends = <String, DateTime>{'squat': inTwoMinutes};
      final keeper = keeperOn();

      await keeper.sync(mayAsk: true);

      expect(await keeper.watchOff().first, isTrue);
      expect(await keeper.watchLate().first, isFalse);
    });
  });
}
