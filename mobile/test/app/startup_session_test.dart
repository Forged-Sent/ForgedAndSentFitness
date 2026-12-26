import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store.dart';
import 'package:forged_and_sent/src/app/startup_session.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';

import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import '../support/fs_test_support.dart';

/// H3 of pull request 172: the start opens the file of the session Auth
/// restored, and reads the session again once it is open. Every open is
/// checked against the session as it is then, the last one too; a handle
/// that does not match is closed and never handed to the app.
void main() {
  const man1 = SignedIn(uid: 'man1', method: SignInMethod.apple);
  const man2 = SignedIn(uid: 'man2', method: SignInMethod.google);

  group('the store the app starts with', () {
    late List<String> opened;
    late List<String> closed;

    StartupStore storeOf(SessionState session) {
      final owner = session is SignedIn ? session.uid : 'local-profile';
      opened.add(owner);
      final store = testStore(ownerId: owner);
      return (
        store: LocalStore(
          ownerId: store.ownerId,
          days: store.days,
          journal: store.journal,
          settings: store.settings,
          workouts: store.workouts,
          close: () async => closed.add(owner),
        ),
        storageFailed: false,
      );
    }

    setUp(() {
      opened = <String>[];
      closed = <String>[];
    });

    test('a session that does not change: his file, opened once', () async {
      final startup = await openStartupForSession(
        () => man1,
        (session) async => storeOf(session),
      );
      expect(startup.store.ownerId, 'man1');
      expect(opened, <String>['man1']);
      expect(closed, isEmpty);
    });

    test('a session that changes during the first open: that file is closed '
        'and the new owner\'s opened', () async {
      SessionState now = man1;
      final startup = await openStartupForSession(() => now, (session) async {
        final made = storeOf(session);
        if (opened.length == 1) now = man2;
        return made;
      });
      expect(startup.store.ownerId, 'man2');
      expect(closed, <String>['man1']);
    });

    test('a session that changes during every open, the last reopen too: no '
        'previous owner\'s file is handed to the app; each is closed, and '
        'the app starts on a store of nobody, which keeps nothing', () async {
      final sessions = <SessionState>[man1, man2, man1, man2, man1, man2];
      var index = 0;
      final startup = await openStartupForSession(() => sessions[index], (
        session,
      ) async {
        final made = storeOf(session);
        index++;
        return made;
      });
      expect(startup.store.ownerId, ActiveStore.nobodyOwner);
      expect(startup.storageFailed, isFalse);
      expect(closed, opened);
    });

    testWidgets('a file that does not open in time: the app starts on a store '
        'that keeps nothing and says so, and a handle that comes late is '
        'closed, never handed to the app', (tester) async {
      final late = Completer<LocalStore>();
      StartupStore? startup;
      unawaited(
        openStartupForSession(
          () => man1,
          (session) => openLocalStoreOrFallback(() => late.future),
        ).then((value) => startup = value),
      );
      await tester.pump(const Duration(seconds: 31));
      expect(startup?.storageFailed, isTrue);
      expect(ActiveStore.isAccountOwner(startup!.store.ownerId), isFalse);

      late.complete(storeOf(man1).store);
      await tester.pump();
      expect(closed, <String>['man1']);

      // The app started with what the start returned, and his session: it
      // says that nothing is saved, and opens no file behind that.
      final app = await pumpApp(
        tester,
        store: startup!.store,
        storageFailed: startup!.storageFailed,
        sessions: FakeSessionRepository(signedInAs: man1),
      );
      expect(
        find.text(
          'Local storage could not be opened. Nothing is saved on this '
          'device.',
        ),
        findsOneWidget,
      );
      expect(app.accountStores, isEmpty);
    });

    testWidgets('the app started on a store of nobody, with his session '
        'restored: it opens his own file and shows Today from it', (
      tester,
    ) async {
      final app = await pumpApp(
        tester,
        store: LocalStore.inMemory(ownerId: ActiveStore.nobodyOwner),
        sessions: FakeSessionRepository(signedInAs: man1),
        accountStores: <String, LocalStore>{
          'man1': await agreedAccountStore('man1'),
        },
      );
      expect(find.byType(TodayPage), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TodayPage)),
      );
      expect(
        container.read(localStoreProvider),
        same(app.accountStores['man1']),
      );
      expect(container.read(storeStatusProvider), StoreStatus.ready);
    });

    testWidgets('a file no longer wanted that does not close in time: the app '
        'starts on a store that keeps nothing, and opens no other file', (
      tester,
    ) async {
      SessionState now = man1;
      StartupStore? startup;
      unawaited(
        openStartupForSession(() => now, (session) async {
          final made = storeOf(session).store;
          now = man2;
          return (
            store: LocalStore(
              ownerId: made.ownerId,
              days: made.days,
              journal: made.journal,
              settings: made.settings,
              workouts: made.workouts,
              close: () => Completer<void>().future,
            ),
            storageFailed: false,
          );
        }).then((value) => startup = value),
      );
      await tester.pump(const Duration(seconds: 31));
      expect(startup?.storageFailed, isTrue);
      expect(opened, <String>['man1']);
    });

    test('a file no longer wanted whose close fails outright: the app starts '
        'on a store that keeps nothing, as when the close never answers, and '
        'opens no other file', () async {
      SessionState now = man1;
      final startup = await openStartupForSession(() => now, (session) async {
        final made = storeOf(session).store;
        now = man2;
        return (
          store: LocalStore(
            ownerId: made.ownerId,
            days: made.days,
            journal: made.journal,
            settings: made.settings,
            workouts: made.workouts,
            close: () async => throw StateError('The test refused the close.'),
          ),
          storageFailed: false,
        );
      });
      expect(startup.storageFailed, isTrue);
      expect(ActiveStore.isAccountOwner(startup.store.ownerId), isFalse);
      expect(opened, <String>['man1']);
    });

    test('a store of nobody at start reads as opening, never as a profile: '
        'the app then opens the file of whoever the session names', () async {
      final container = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(
            LocalStore.inMemory(ownerId: ActiveStore.nobodyOwner),
          ),
          accountStoreOpenerProvider.overrideWithValue(
            (String uid) async => testStore(ownerId: uid),
          ),
          profileStoreOpenerProvider.overrideWithValue(
            () async => testStore(ownerId: 'local-profile'),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(storeStatusProvider), StoreStatus.opening);
      await container.read(activeStoreProvider.notifier).showProfile();
      expect(container.read(localStoreProvider).ownerId, 'local-profile');
      expect(container.read(storeStatusProvider), StoreStatus.ready);
    });
  });
}
