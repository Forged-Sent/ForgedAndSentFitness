import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/appearance.dart';
import 'package:forged_and_sent/src/features/settings/presentation/appearance_card.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';

import '../../support/fs_test_support.dart';

Finder _choice(Appearance look) =>
    find.byKey(ValueKey<String>('fs-appearance-${look.name}'));

/// A settings store that can refuse to save, and to be read.
class _Settings extends MemorySettingsRepository {
  _Settings({super.appearance, this.durable = true});

  @override
  final bool durable;

  bool failWrites = false;
  bool failReads = false;

  /// Set to a read that never answers.
  StreamController<Appearance>? silentReads;

  /// The one look it refuses to save.
  Appearance? failOnly;

  /// How many saves were asked for.
  int saves = 0;

  /// While set, a save waits for it, and so does a read.
  Completer<void>? held;

  @override
  Stream<Appearance> watchAppearance() => silentReads != null
      ? silentReads!.stream
      : held != null
      ? Stream<void>.fromFuture(
          held!.future,
        ).asyncExpand((_) => super.watchAppearance())
      : failReads
      ? Stream<Appearance>.error(StateError('The test refused this read.'))
      : super.watchAppearance();

  /// What is stored, also while the app cannot read it.
  Future<Appearance> get stored => super.watchAppearance().first;

  @override
  Future<void> setAppearance(Appearance appearance) async {
    saves++;
    await held?.future;
    if (failWrites || appearance == failOnly) {
      throw StateError('The test refused this save.');
    }
    return super.setAppearance(appearance);
  }
}

LocalStore _storeWith(_Settings settings) {
  final days = TestDayRepository();
  return LocalStore(
    ownerId: 'local-test',
    days: days,
    journal: TestJournalRepository(),
    settings: settings,
    workouts: TestWorkoutRepository(days),
    close: () async {},
  );
}

/// The look on the screen now.
Brightness _look(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(SettingsPage))).brightness;

void main() {
  setUpAll(loadAppFonts);

  for (final waiting in [true, false]) {
    testWidgets(
      'a replaced store cannot keep the appearance or take new writes (waiting $waiting)',
      (tester) async {
        final old = _Settings();
        await pumpApp(
          tester,
          store: _storeWith(old),
          themeMode: ThemeMode.system,
        );
        await openSettings(tester);
        final stale = tester
            .widget<FsButton>(_choice(Appearance.phone))
            .onPressed!;
        if (waiting) {
          old.held = Completer<void>();
          old.failWrites = true;
        }
        await tapVisible(tester, _choice(Appearance.dark));
        expect(_look(tester), Brightness.dark);
        expect(old.saves, 1);

        final next = _Settings(appearance: Appearance.light);
        await pumpApp(
          tester,
          store: _storeWith(next),
          themeMode: ThemeMode.system,
        );
        expect(_look(tester), Brightness.light);
        stale();
        await tester.pumpAndSettle();
        expect(next.saves, 0);
        await tapVisible(tester, _choice(Appearance.dark));
        expect(next.saves, 1);
        expect(await tester.runAsync(() => next.stored), Appearance.dark);

        old.held?.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(old.saves, 1);
        expect(next.saves, 1);
        expect(_look(tester), Brightness.dark);
        expect(find.text('That did not save. Try again.'), findsNothing);
      },
    );
  }

  for (final phoneLook in Brightness.values) {
    testWidgets('on a ${phoneLook.name} phone: dark, light and the phone\'s '
        'own look, immediately and on an in-memory relaunch', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      var app = await pumpApp(tester, themeMode: ThemeMode.system);
      await openSettings(tester);
      expect(_look(tester), phoneLook);
      for (final (choice, expected) in <(Appearance, Brightness)>[
        (Appearance.dark, Brightness.dark),
        (Appearance.light, Brightness.light),
        (Appearance.phone, phoneLook),
      ]) {
        await tapVisible(tester, _choice(choice));
        expect(_look(tester), expected, reason: '$choice');
        app = await relaunchApp(tester, app, themeMode: ThemeMode.system);
        await openSettings(tester);
        expect(_look(tester), expected, reason: '$choice, opened again');
        // Only "Follow the phone" goes along when the phone changes.
        final other = phoneLook == Brightness.dark
            ? Brightness.light
            : Brightness.dark;
        tester.platformDispatcher.platformBrightnessTestValue = other;
        await tester.pumpAndSettle();
        expect(
          _look(tester),
          choice == Appearance.phone ? other : expected,
          reason: '$choice, after the phone changed',
        );
        tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('the app is in the look he taps at once, while it is still being '
      'saved, and goes back to the last saved one if that fails', (
    tester,
  ) async {
    final settings = _Settings(appearance: Appearance.light);
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    void expectShown(Appearance choice, Brightness look) {
      expect(_look(tester), look);
      for (final other in Appearance.values) {
        expect(
          tester.widget<FsButton>(_choice(other)).selected,
          other == choice,
          reason: other.name,
        );
      }
    }

    var held = settings.held = Completer<void>();
    await tapVisible(tester, _choice(Appearance.dark));
    expectShown(Appearance.dark, Brightness.dark);
    settings.failWrites = true;
    held.complete();
    await tester.pumpAndSettle();
    expectShown(Appearance.light, Brightness.light);

    // The same after one that was saved since the app was opened.
    settings
      ..held = null
      ..failWrites = false;
    await tapVisible(tester, _choice(Appearance.dark));
    held = settings.held = Completer<void>();
    await tapVisible(tester, _choice(Appearance.light));
    expectShown(Appearance.light, Brightness.light);
    settings.failWrites = true;
    held.complete();
    await tester.pumpAndSettle();
    expectShown(Appearance.dark, Brightness.dark);
    settings.held = null;
    expect(
      await tester.runAsync(() => settings.watchAppearance().first),
      Appearance.dark,
    );
  });

  testWidgets('a choice that cannot be saved changes nothing and says so; '
      'one saved after it leaves no notice', (tester) async {
    final settings = _Settings(appearance: Appearance.dark)..failWrites = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    final problem = find.byKey(
      const ValueKey<String>('fs-appearance-not-saved'),
    );
    await tapVisible(tester, _choice(Appearance.light));
    expect(problem, findsOneWidget);
    expect(_look(tester), Brightness.dark);
    settings.failWrites = false;
    await tapVisible(tester, _choice(Appearance.light));
    expect(problem, findsNothing);
    expect(_look(tester), Brightness.light);
  });

  testWidgets('tapping Dark and then Light while Dark is being saved ends on '
      'Light', (tester) async {
    final settings = _Settings();
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    final held = settings.held = Completer<void>();
    await tester.ensureVisible(_choice(Appearance.dark));
    await tester.tap(_choice(Appearance.dark));
    await tester.tap(_choice(Appearance.light));
    await tester.pump();
    settings.held = null;
    held.complete();
    await tester.pumpAndSettle();
    expect(_look(tester), Brightness.light);
    expect(
      await tester.runAsync(() => settings.watchAppearance().first),
      Appearance.light,
    );
  });

  testWidgets('the same choice tapped twice is saved once', (tester) async {
    final settings = _Settings();
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    final held = settings.held = Completer<void>();
    await tester.ensureVisible(_choice(Appearance.dark));
    await tester.tap(_choice(Appearance.dark));
    await tester.tap(_choice(Appearance.dark));
    await tester.pump();
    settings.held = null;
    held.complete();
    await tester.pumpAndSettle();
    expect(settings.saves, 1);
    expect(_look(tester), Brightness.dark);
  });

  testWidgets('a choice that fails to save after he left Settings is told '
      'when he is back, and a newer choice made there wins', (tester) async {
    final settings = _Settings();
    // A dark phone: light on the screen is his choice and not the phone's.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    var held = settings.held = Completer<void>();
    settings.failWrites = true;
    await tapVisible(tester, _choice(Appearance.dark));
    await systemBack(tester);
    held.complete();
    await tester.pumpAndSettle();
    await openSettings(tester);
    final problem = find.byKey(
      const ValueKey<String>('fs-appearance-not-saved'),
    );
    expect(problem, findsOneWidget);

    settings.failWrites = false;
    held = settings.held = Completer<void>();
    await tapVisible(tester, _choice(Appearance.dark));
    await systemBack(tester);
    await openSettings(tester);
    await tapVisible(tester, _choice(Appearance.light));
    settings.held = null;
    held.complete();
    await tester.pumpAndSettle();
    expect(_look(tester), Brightness.light);
    expect(problem, findsNothing);
    expect(
      await tester.runAsync(() => settings.watchAppearance().first),
      Appearance.light,
    );
  });

  testWidgets('a second failure is told again: the notice goes while he tries '
      'and comes back', (tester) async {
    final settings = _Settings()..failWrites = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    final problem = find.byKey(
      const ValueKey<String>('fs-appearance-not-saved'),
    );
    await tapVisible(tester, _choice(Appearance.dark));
    expect(problem, findsOneWidget);
    final held = settings.held = Completer<void>();
    await tapVisible(tester, _choice(Appearance.dark));
    expect(problem, findsNothing);
    held.complete();
    await tester.pumpAndSettle();
    expect(problem, findsOneWidget);
  });

  testWidgets('a try that fails at once is told again: the notice is a new '
      'one', (tester) async {
    final handle = tester.ensureSemantics();
    final settings = _Settings()..failWrites = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    final problem = find.byKey(
      const ValueKey<String>('fs-appearance-not-saved'),
    );
    // What a screen reader is given: the words, in a live region. That it
    // speaks them is NOT VERIFIED here; no test can hear a phone.
    void expectTold() {
      final node = tester.getSemantics(problem);
      expect(node.label, 'That did not save. Try again.');
      expect(node.flagsCollection.isLiveRegion, isTrue);
    }

    await tapVisible(tester, _choice(Appearance.dark));
    expectTold();
    final first = tester.getSemantics(problem).id;
    await tester.tap(_choice(Appearance.dark));
    await tester.pumpAndSettle();
    expect(problem, findsOneWidget);
    expectTold();
    expect(tester.getSemantics(problem).id, isNot(first));
    handle.dispose();
  });

  testWidgets('says "Kept on this phone." only where the store keeps it; '
      'where nothing is kept it says so', (tester) async {
    await pumpApp(
      tester,
      store: _storeWith(_Settings()),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    expect(find.text('Kept on this phone.'), findsOneWidget);
    expect(find.text(appearanceNotKept), findsNothing);
  });

  testWidgets('in a store that keeps nothing, as the web preview has, the '
      'card does not promise it is kept', (tester) async {
    // It is the settings that count: the days of this store are kept.
    final store = _storeWith(_Settings(durable: false));
    expect(store.days.durable, isTrue);
    await pumpApp(tester, store: store, themeMode: ThemeMode.system);
    await openSettings(tester);
    await tapVisible(tester, _choice(Appearance.dark));
    expect(find.text('Kept on this phone.'), findsNothing);
    expect(find.text(appearanceNotKept), findsOneWidget);
  });

  testWidgets('Dark saved and Light after it not, when his choice could not '
      'be read before: the app is dark and says so', (tester) async {
    final settings = _Settings()..failReads = true;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    settings
      ..failReads = false
      ..failOnly = Appearance.light;
    await tester.ensureVisible(_choice(Appearance.dark));
    // Dark is still on its way when he taps Light: Light waits behind it.
    final held = settings.held = Completer<void>();
    await tester.tap(_choice(Appearance.dark));
    await tester.tap(_choice(Appearance.light));
    await tester.pump();
    expect(settings.saves, 1);
    settings.held = null;
    held.complete();
    await tester.pumpAndSettle();
    expect(settings.saves, 2);
    expect(
      await tester.runAsync(() => settings.watchAppearance().first),
      Appearance.dark,
    );
    expect(_look(tester), Brightness.dark);
    expect(
      find.byKey(const ValueKey<String>('fs-appearance-not-saved')),
      findsOneWidget,
    );
  });

  testWidgets('if his choice can be read at the start and not after it, the '
      'app stays in it', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(
            _storeWith(_Settings()..failReads = true),
          ),
          startAppearanceProvider.overrideWithValue(Appearance.dark),
        ],
        child: const ForgedSentApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Navigator).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('the app draws nothing until his choice is read, and its first '
      'frame is in that look', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final held = Completer<void>();
    final settings = _Settings(appearance: Appearance.light)..held = held;
    // Started in real time: the store answers outside the test's clock.
    late Future<void> started;
    await tester.runAsync(() async {
      started = startApp(
        openStore: () async =>
            (store: _storeWith(settings), storageFailed: false),
      );
      await pumpEventQueue();
    });
    await tester.pump();
    expect(find.byType(ForgedSentApp), findsNothing);
    await tester.runAsync(() async {
      settings.held = null;
      held.complete();
      await started;
    });
    await tester.pump();
    expect(
      Theme.of(tester.element(find.byType(Navigator).first)).brightness,
      Brightness.light,
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a choice made after the stored one could not be read takes '
      'effect at once', (tester) async {
    final settings = _Settings()..failReads = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    settings.failReads = false;
    for (final (choice, look) in <(Appearance, Brightness)>[
      (Appearance.dark, Brightness.dark),
      (Appearance.light, Brightness.light),
    ]) {
      await tapVisible(tester, _choice(choice));
      expect(_look(tester), look);
    }
  });

  for (final (look, phoneLook, expected)
      in <(Appearance, Brightness, Brightness)>[
        (Appearance.dark, Brightness.light, Brightness.dark),
        (Appearance.light, Brightness.dark, Brightness.light),
        (Appearance.phone, Brightness.dark, Brightness.dark),
      ]) {
    testWidgets('the first frame is ${expected.name} when ${look.name} is '
        'chosen on a ${phoneLook.name} phone, before the store answers', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final store = _storeWith(_Settings()..held = Completer<void>());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            startAppearanceProvider.overrideWithValue(look),
          ],
          child: const ForgedSentApp(),
        ),
      );
      expect(
        Theme.of(tester.element(find.byType(Navigator).first)).brightness,
        expected,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  // Real SQLite in a temporary folder, saved to, closed and opened again, all
  // inside ONE bounded runAsync and with nothing else in it: no widget, no
  // pump, no fake clock. The app is then started by startApp itself (preview
  // mode: no Firebase, and the store is the test's own, never the phone's).
  // Its settings are a stub whose first read answers with what the real file
  // gave back, and whose later reads (the app's own live read) wait until the
  // test lets them answer. So no screen ever waits on a real database, and
  // the first frame can only be in the look startApp read before it began.
  // Choosing in the UI is tested separately, above.
  Brightness firstFrameLook(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Navigator).first)).brightness;

  for (final (saved, before, phoneLook, expected)
      in <(Appearance, Appearance, Brightness, Brightness)>[
        (Appearance.dark, Appearance.light, Brightness.light, Brightness.dark),
        (Appearance.light, Appearance.dark, Brightness.dark, Brightness.light),
        (Appearance.phone, Appearance.dark, Brightness.light, Brightness.light),
        (Appearance.phone, Appearance.light, Brightness.dark, Brightness.dark),
      ]) {
    testWidgets('after SQLite reopens with ${saved.name} (was ${before.name}), '
        'startApp receives the recovered value through the test store and '
        'draws ${expected.name} on a ${phoneLook.name} phone at first frame', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      // The only place real SQLite is used. Everything in it runs on the real
      // clock, and the timeout is a real one, so a stuck database fails here
      // after 30 seconds instead of stalling the run.
      Future<Appearance> saveCloseReopenRead() async {
        final folder = await Directory.systemTemp.createTemp('fs-look-cold-');
        try {
          final first = await openLocalStoreIn(folder, background: false);
          expect(first.settings.durable, isTrue);
          await first.settings.setAppearance(before);
          await first.settings.setAppearance(saved);
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await first.close();
          final second = await openLocalStoreIn(folder, background: false);
          try {
            return await second.settings.watchAppearance().first;
          } finally {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            await second.close();
          }
        } finally {
          await folder.delete(recursive: true);
        }
      }

      final stored = await tester.runAsync(
        () => saveCloseReopenRead().timeout(const Duration(seconds: 30)),
      );
      expect(stored, saved, reason: 'what the reopened file holds');

      // The stub read: the first listener (startApp's own read before the
      // first frame) is answered with the stored look; every later listener
      // (the app's live read) hears nothing until the test releases it.
      late final StreamController<Appearance> live;
      var served = false;
      live = StreamController<Appearance>.broadcast(
        onListen: () {
          if (served) return;
          served = true;
          scheduleMicrotask(() => live.add(stored!));
        },
      );
      addTearDown(live.close);
      final store = _storeWith(_Settings()..silentReads = live);

      await tester.runAsync(
        () => startApp(
          openStore: () async => (store: store, storageFailed: false),
        ).timeout(const Duration(seconds: 30)),
      );
      // One frame, before the live read has answered: the look can only be
      // the one startApp read before it started the app.
      await tester.pump();
      expect(firstFrameLook(tester), expected, reason: 'the first frame');
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(ForgedSentApp)),
        ).read(startAppearanceProvider),
        saved,
        reason: 'the look startApp handed to the app',
      );

      // The app's own live read now answers with the same stored look, and
      // the frame does not change.
      live.add(saved);
      await tester.pump();
      await tester.pump();
      expect(firstFrameLook(tester), expected, reason: 'after the live read');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  test('the look the app starts with is the stored one; a store that cannot '
      'be read leaves the phone\'s', () async {
    final settings = _Settings(appearance: Appearance.light);
    expect(await startAppearance(_storeWith(settings)), Appearance.light);
    settings.failReads = true;
    expect(await startAppearance(_storeWith(settings)), Appearance.phone);
  });

  test('a store that never answers does not keep the app from starting: the '
      'phone\'s look after the wait', () async {
    final settings = _Settings(appearance: Appearance.light)
      ..held = Completer<void>();
    expect(
      await startAppearance(
        _storeWith(settings),
        wait: const Duration(milliseconds: 20),
      ),
      Appearance.phone,
    );
  });

  test('a first read that takes too long is given up, not left open', () async {
    var open = false;
    final reads = StreamController<Appearance>(
      onListen: () => open = true,
      onCancel: () => open = false,
    );
    final started = startAppearance(
      _storeWith(_Settings()..silentReads = reads),
      wait: const Duration(milliseconds: 20),
    );
    expect(open, isTrue);
    expect(await started, Appearance.phone);
    expect(open, isFalse);
  });

  testWidgets('while the stored choice is never read, a choice that is saved '
      'is the look and the one marked on the card', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final reads = StreamController<Appearance>();
    addTearDown(reads.close);
    final settings = _Settings(appearance: Appearance.dark)
      ..silentReads = reads;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    expect(_look(tester), Brightness.light);
    var saves = 0;
    for (final (choice, look) in <(Appearance, Brightness)>[
      (Appearance.dark, Brightness.dark),
      (Appearance.light, Brightness.light),
    ]) {
      await tapVisible(tester, _choice(choice));
      expect(_look(tester), look);
      expect(tester.widget<FsButton>(_choice(choice)).selected, isTrue);
      expect(settings.saves, ++saves);
      expect(await tester.runAsync(() => settings.stored), choice);
    }
    // The read is answered at last, with what was stored before he chose.
    reads.add(Appearance.dark);
    await tester.pumpAndSettle();
    expect(_look(tester), Brightness.light);
    expect(tester.widget<FsButton>(_choice(Appearance.light)).selected, isTrue);
  });

  testWidgets('if nothing could be read and his first save fails too, the app '
      'reads again: it takes the look that is stored, or follows the phone '
      'while that cannot be read', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final settings = _Settings(appearance: Appearance.dark)
      ..failReads = true
      ..failWrites = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    await tapVisible(tester, _choice(Appearance.light));
    expect(tester.widget<FsButton>(_choice(Appearance.phone)).selected, isTrue);
    expect(_look(tester), Brightness.light);

    settings.failReads = false;
    await tapVisible(tester, _choice(Appearance.light));
    expect(tester.widget<FsButton>(_choice(Appearance.dark)).selected, isTrue);
    expect(_look(tester), Brightness.dark);
  });

  testWidgets('if his first save fails while the stored look is still being '
      'read, and that read then fails, the app reads again and takes it', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final reads = StreamController<Appearance>();
    addTearDown(reads.close);
    final settings = _Settings(appearance: Appearance.dark)
      ..silentReads = reads
      ..failWrites = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    await tapVisible(tester, _choice(Appearance.light));
    expect(_look(tester), Brightness.light);

    settings.silentReads = null;
    reads.addError(StateError('The test refused this read.'));
    await tester.pumpAndSettle();
    expect(tester.widget<FsButton>(_choice(Appearance.dark)).selected, isTrue);
    expect(_look(tester), Brightness.dark);
  });

  testWidgets('when the first read was given up, the app takes the stored look '
      'once the read it makes itself is answered', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final settings = _Settings()..silentReads = StreamController<Appearance>();
    final store = _storeWith(settings);
    final start = await tester.runAsync(
      () => startAppearance(store, wait: const Duration(milliseconds: 20)),
    );
    expect(start, Appearance.phone);
    final reads = settings.silentReads = StreamController<Appearance>();
    addTearDown(reads.close);
    await pumpApp(tester, store: store, themeMode: ThemeMode.system);
    await openSettings(tester);
    expect(_look(tester), Brightness.light);
    reads.add(Appearance.dark);
    await tester.pumpAndSettle();
    expect(_look(tester), Brightness.dark);
    expect(tester.widget<FsButton>(_choice(Appearance.dark)).selected, isTrue);
  });

  testWidgets('a screen reader hears which look is chosen and can change it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await openSettings(tester);
    await tester.ensureVisible(_choice(Appearance.light));
    expect(
      tester.getSemantics(_choice(Appearance.phone)),
      isSemantics(label: 'Follow the phone', isButton: true, isSelected: true),
    );
    const labels = <Appearance, String>{
      Appearance.dark: 'Dark',
      Appearance.light: 'Light',
      Appearance.phone: 'Follow the phone',
    };
    for (final chosen in labels.keys) {
      await semanticsTap(tester, _choice(chosen));
      for (final MapEntry(key: look, value: label) in labels.entries) {
        expect(
          tester.getSemantics(_choice(look)),
          isSemantics(
            label: label,
            isButton: true,
            hasTapAction: true,
            isSelected: look == chosen,
          ),
          reason: '$label after $chosen',
        );
      }
    }
    handle.dispose();
  });

  testWidgets('at 3.12 times the text size on a 375 by 667 screen all three '
      'are in reach', (tester) async {
    await pumpApp(tester, size: const Size(375, 667), textScale: 3.12);
    await openSettings(tester);
    for (final look in Appearance.values) {
      await tapVisible(tester, _choice(look));
      expect(
        tester.getRect(_choice(look)).right,
        lessThanOrEqualTo(375),
        reason: look.name,
      );
      expect(tester.widget<FsButton>(_choice(look)).selected, isTrue);
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: _choice(look), matching: find.byType(RichText)),
      );
      expect(text.didExceedMaxLines, isFalse, reason: look.name);
    }
    expect(tester.takeException(), isNull);
  });

  // These record what the screen looks like. The maintainer decided that
  // there is a choice; he has not approved these images. Windows only.
  for (final (look, phoneLook) in <(Appearance, Brightness)>[
    (Appearance.dark, Brightness.light),
    (Appearance.light, Brightness.dark),
  ]) {
    testWidgets('golden: Settings, ${look.name} chosen on a '
        '${phoneLook.name} phone', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(
        tester,
        store: _storeWith(_Settings(appearance: look)),
        themeMode: ThemeMode.system,
      );
      await openSettings(tester);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/settings_${look.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }
}
