import 'dart:async';

import '../features/session/application/session.dart';
import 'active_store.dart';
import 'local_store.dart';
import 'open_local_store.dart';

/// The owner whose file [session] asks for: his uid, or null when signed
/// out.
String? ownerOfSession(SessionState session) =>
    session is SignedIn ? session.uid : null;

/// Whether [startup] is the store [session] asks for: his own file, or,
/// signed out, the signed-out profile's. A store that keeps nothing because
/// no file could be opened (FNS-002) is never anybody's, so it stands.
bool startupMatches(StartupStore startup, SessionState session) =>
    startup.storageFailed ||
    ownerOfSession(session) == startup.store.ownerId ||
    (session is SignedOut &&
        !ActiveStore.isAccountOwner(startup.store.ownerId));

/// Opens the store the app starts with for the session Auth restored, and
/// checks every open against the session as it is when that open ends: a
/// store opened for an owner the session no longer names is closed, never
/// handed to the app, and the file of the owner it names now is opened
/// instead, at most [reopens] times. If the session is still moving after
/// that, the app starts on a store of nobody, which keeps nothing and
/// reads as opening, and follows the session from there (H3 of pull
/// request 172), so it never starts on the previous owner's file.
///
/// A file no longer wanted that does not close within [ActiveStore.openWait]
/// is not waited for, and one whose close fails is not tried again: the app
/// starts as when no file can be opened, and opens none until it is started
/// again, so none is opened beside it.
Future<StartupStore> openStartupForSession(
  SessionState Function() current,
  Future<StartupStore> Function(SessionState session) open, {
  int reopens = 3,
}) async {
  var startup = await open(current());
  for (var tries = 0; ; tries++) {
    if (startupMatches(startup, current())) return startup;
    try {
      await startup.store.close().timeout(ActiveStore.openWait);
    } catch (_) {
      // Not closed in time, or not closed at all: either way his file may
      // still be open, so none is opened beside it.
      return (store: LocalStore.inMemory(), storageFailed: true);
    }
    if (tries == reopens) {
      return (
        store: LocalStore.inMemory(ownerId: ActiveStore.nobodyOwner),
        storageFailed: false,
      );
    }
    startup = await open(current());
  }
}
