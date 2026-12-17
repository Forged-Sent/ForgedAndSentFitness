import 'dart:async';

import 'active_store.dart';
import 'local_store.dart';
import 'open_local_store_web.dart'
    if (dart.library.io) 'open_local_store_native.dart'
    as platform;

/// Opens the member's local store for this platform.
///
/// On a phone: his SQLite file, through Drift. In the web preview: memory
/// only (ADR-0005: web must not claim to save).
Future<LocalStore> openLocalStore() => platform.openLocalStore();

/// Opens a signed-in man's own store, made at his first sign-in on this
/// phone: on a phone his own SQLite file, named by his account's id, apart
/// from the signed-out profile's file; in the web preview, memory only.
Future<LocalStore> openAccountStore(String uid) =>
    platform.openAccountStore(uid);

/// What start-up has to work with: a store, and whether it is the member's
/// real one.
typedef StartupStore = ({LocalStore store, bool storageFailed});

/// Opens the member's local store with [open]. If that fails, for example
/// because his database file is corrupt, the app still starts: with a
/// store that keeps nothing, and `storageFailed` set, so the app opens on
/// the status page and says that nothing is saved.
///
/// A file that has not opened within [ActiveStore.openWait] counts as one
/// that cannot be opened, so the start never waits without end. In that
/// state the app opens no file again until it is started again; if the file
/// opens late after all, that handle is closed unused.
Future<StartupStore> openLocalStoreOrFallback([
  Future<LocalStore> Function() open = openLocalStore,
]) async {
  try {
    final opening = open();
    final store = await opening.timeout(
      ActiveStore.openWait,
      onTimeout: () {
        unawaited(
          opening.then((late) => late.close()).catchError((Object _) {}),
        );
        throw const StoreStalled();
      },
    );
    return (store: store, storageFailed: false);
  } catch (_) {
    return (store: LocalStore.inMemory(), storageFailed: true);
  }
}
