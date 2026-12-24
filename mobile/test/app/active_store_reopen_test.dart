import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';

import '../support/fs_test_support.dart';

/// The review of S4a slice 2 at `87df3a8` (2026-12-23): an open of his file
/// that waited for the file's earlier close asks again who is wanted before
/// it opens anything, so the file of a man no longer signed in is not
/// opened behind the session (the locked-file boundary of the design).
void main() {
  test('he signs in again while his earlier handle is still held, then '
      'signs out before it closes: his file is not opened again', () async {
    final opened = <String>[];
    final closed = <String>[];
    LocalStore file(String uid) {
      final plain = testStore(ownerId: uid);
      return LocalStore(
        ownerId: uid,
        days: plain.days,
        journal: plain.journal,
        settings: plain.settings,
        workouts: plain.workouts,
        close: () async => closed.add(uid),
      );
    }

    final first = file('man1');
    final container = ProviderContainer(
      overrides: [
        startupStoreProvider.overrideWithValue(first),
        accountStoreOpenerProvider.overrideWithValue((String uid) async {
          opened.add(uid);
          return file(uid);
        }),
        profileStoreOpenerProvider.overrideWithValue(() async => testStore()),
      ],
    );
    addTearDown(container.dispose);
    final stores = container.read(activeStoreProvider.notifier);
    expect(container.read(storeStatusProvider), StoreStatus.ready);

    // Work on his file holds it open.
    final release = Completer<void>();
    final held = stores.hold(first, () => release.future);
    // He signs out: his file waits for that work before it closes.
    await stores.showProfile();
    expect(closed, isEmpty);
    // He signs in again: the new open waits for the old close.
    final again = stores.showAccount('man1').catchError((Object _) {});
    await pumpEventQueue();
    expect(opened, isEmpty);
    // He signs out again before it closes.
    await stores.showProfile();

    release.complete();
    await held;
    await again;
    await pumpEventQueue();
    expect(opened, isEmpty, reason: 'nobody signed in wants his file');
    expect(closed, <String>['man1']);
    expect(
      ActiveStore.isAccountOwner(container.read(localStoreProvider).ownerId),
      isFalse,
    );

    // A sign-in after that opens it afresh.
    await stores.showAccount('man1');
    expect(opened, <String>['man1']);
    expect(container.read(localStoreProvider).ownerId, 'man1');
  });
}
