import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

/// The store the app started with: the signed-out profile's file, or the
/// file of the man whose session the phone restored. `main` opens it before
/// the first frame; tests supply their own.
final startupStoreProvider = Provider<LocalStore>(
  (ref) => throw StateError('startupStoreProvider was not given a store.'),
);

/// Whether no file could be opened at the start, so the app runs on a store
/// that keeps nothing until it is started again (FNS-002). While this is so
/// no account's file is opened either: nobody can sign in. `main` and the
/// tests supply it.
final startupStorageFailedProvider = Provider<bool>((ref) => false);

/// Opens a signed-in man's own file, making it at his first sign-in on
/// this phone (FNS-005: "the account's own file opened after sign-in, made
/// at his first"). `main` and the tests supply it.
final accountStoreOpenerProvider =
    Provider<Future<LocalStore> Function(String uid)>(
      (ref) => throw StateError('accountStoreOpenerProvider was not given.'),
    );

/// Opens the phone's signed-out profile, the store shown whenever nobody is
/// signed in (decision Q10). `main` and the tests supply it.
final profileStoreOpenerProvider = Provider<Future<LocalStore> Function()>(
  (ref) => throw StateError('profileStoreOpenerProvider was not given.'),
);

/// Whether the store shown is the one of whoever the session says.
enum StoreStatus {
  /// It is: the screens may show it.
  ready,

  /// The owner changed and his store is being opened. Nothing of anyone is
  /// shown meanwhile.
  opening,

  /// His store could not be opened. Nothing of anyone is shown; the app
  /// offers to try again.
  failed,
}

/// The store of whoever the phone shows now, and whether it is ready.
///
/// Every repository the screens use is made from this store, through
/// `localStoreProvider`. When it changes, each provider that read the old
/// store is thrown away and made again from the new one, so nothing that
/// held one owner's data is left for the next (architecture 5.7). While a
/// new owner's store opens, or if it cannot be opened, the store shown is
/// an empty one that keeps nothing, and the status says so: no screen
/// reads or writes the previous owner's file in between.
final activeStoreProvider = NotifierProvider<ActiveStore, LocalStore>(
  ActiveStore.new,
);

/// The status of the store shown: see [StoreStatus].
final storeStatusProvider = NotifierProvider<StoreStatusNotifier, StoreStatus>(
  StoreStatusNotifier.new,
);

class StoreStatusNotifier extends Notifier<StoreStatus> {
  @override
  StoreStatus build() =>
      // A start on a store of nobody (H3): nobody's file is shown until the
      // session's own is opened.
      ref.watch(startupStoreProvider).ownerId == ActiveStore.nobodyOwner
      ? StoreStatus.opening
      : StoreStatus.ready;

  void set(StoreStatus status) => state = status;
}

/// The one place that moves the app from one owner's store to another's.
///
/// Every change of owner names the owner wanted. An open that finishes for
/// an owner no longer wanted is closed and never shown, so a slow open of
/// one man's file can never be shown after the session moved on. Every ask
/// for an owner whose file is already opening shares that open, whatever
/// was asked in between, so his file is never opened twice; and each file
/// opened is shown, or closed, once, by the open itself.
///
/// A store taken away is closed only once the work that holds it is done
/// (see [hold]); its owner's file is opened again only after that.
///
/// No wait here is without end. A file that has not opened within
/// [openWait], for whatever reason, work that still holds his old handle
/// included, is told as failed, so he can try again or sign out. The open
/// goes on behind that: when the old handle is closed at last, the file is
/// opened and shown, if he is still the one wanted. So no second handle is
/// ever opened beside one that may still write.
class ActiveStore extends Notifier<LocalStore> {
  /// How long an open is waited for before the app says it failed.
  static const Duration openWait = Duration(seconds: 30);

  /// How long one read or write of his file is waited for (see [within]).
  static const Duration localWait = Duration(seconds: 10);

  LocalStore? _profile;

  /// The owner the latest call asked for: an account's uid, or null for
  /// the signed-out profile.
  String? _wanted;

  /// The open of the profile's file under way, if one is.
  Future<LocalStore>? _openingProfile;

  /// The opens under way, by uid.
  final Map<String, Future<void>> _opening = <String, Future<void>>{};

  /// The closes under way, by uid: his file is not opened again until it
  /// is closed.
  final Map<String, Future<void>> _closing = <String, Future<void>>{};

  /// How many pieces of work hold each store (see [hold]), and who waits
  /// for them to end.
  final Map<LocalStore, int> _holds = Map<LocalStore, int>.identity();
  final Map<LocalStore, Completer<void>> _freed =
      Map<LocalStore, Completer<void>>.identity();

  @override
  LocalStore build() {
    final start = ref.watch(startupStoreProvider);
    // A store of nobody is never taken for the signed-out profile.
    if (!isAccountOwner(start.ownerId) && start.ownerId != nobodyOwner) {
      _profile = start;
    }
    _wanted = isAccountOwner(start.ownerId) ? start.ownerId : null;
    return start;
  }

  /// Every owner that is not an account starts with `local-`: a signed-out
  /// profile, the store that stands in when no file could be opened or in
  /// the web preview ([fallbackOwner]), and nobody ([nobodyOwner]). Any
  /// other owner is an account, named by its uid. A file is opened only for
  /// a uid of letters and digits, so no account is ever taken for one of
  /// them.
  static bool isAccountOwner(String ownerId) => !ownerId.startsWith('local-');

  /// The owner of the store that keeps nothing: see [isAccountOwner].
  static const String fallbackOwner = 'local-preview';

  /// Whether [store] is the one shown now, and ready.
  bool isShownAndReady(LocalStore store) =>
      identical(state, store) &&
      ref.read(storeStatusProvider) == StoreStatus.ready;

  /// Runs [work] on [store], which is not closed until [work] ends, even if
  /// it is taken away meanwhile. Work that must end with the owner it began
  /// with (the record of his agreement, and its note in his file) runs
  /// here; it checks [isShownAndReady] itself before it acts on what it
  /// found.
  Future<T> hold<T>(LocalStore store, Future<T> Function() work) async {
    _holds[store] = (_holds[store] ?? 0) + 1;
    try {
      return await work();
    } finally {
      final left = _holds[store]! - 1;
      if (left == 0) {
        _holds.remove(store);
        _freed.remove(store)?.complete();
      } else {
        _holds[store] = left;
      }
    }
  }

  /// How many reads or writes of each store did not answer in time and have
  /// not ended yet.
  final Map<LocalStore, int> _stalled = Map<LocalStore, int>.identity();

  /// Runs [operation], one read or write of [store]'s file, and waits for it
  /// no longer than [localWait]. One that takes longer throws
  /// [StoreStalled], so the work around it ends and he is told. The store is
  /// set apart until that operation ends: it stays held, so it is not closed
  /// and his file is not opened again beside it, and nothing more is asked
  /// of it here, so nothing can be written out of turn.
  Future<T> within<T>(LocalStore store, Future<T> Function() operation) {
    if (_stalled.containsKey(store)) {
      return Future<T>.error(const StoreStalled(), StackTrace.current);
    }
    final running = hold(store, operation);
    return running.timeout(
      localWait,
      onTimeout: () {
        _stalled[store] = (_stalled[store] ?? 0) + 1;
        void ended() {
          final left = _stalled[store]! - 1;
          if (left == 0) {
            _stalled.remove(store);
          } else {
            _stalled[store] = left;
          }
        }

        running.then<void>((_) => ended(), onError: (Object _) => ended());
        throw const StoreStalled();
      },
    );
  }

  /// Waits for [opening] no longer than [openWait]. If it is not there by
  /// then and [wanted] still says so, the status is failed and this throws
  /// [StoreStalled]; the open itself goes on.
  Future<void> _inTime(Future<void> opening, bool Function() wanted) =>
      opening.timeout(
        openWait,
        onTimeout: () {
          if (ref.mounted &&
              wanted() &&
              ref.read(storeStatusProvider) == StoreStatus.opening) {
            ref.read(storeStatusProvider.notifier).set(StoreStatus.failed);
          }
          throw const StoreStalled();
        },
      );

  /// Shows [uid]'s own file: opened, or made if this is his first sign-in on
  /// this phone. Nothing of the profile's file comes with it (adoption is
  /// slice 5's). Throws if it cannot be opened; the status is then failed.
  Future<void> showAccount(String uid) {
    _wanted = uid;
    if (state.ownerId == uid &&
        ref.read(storeStatusProvider) == StoreStatus.ready) {
      return Future<void>.value();
    }
    _takeAway();
    var opening = _opening[uid];
    if (opening == null) {
      final done = Completer<void>();
      opening = _opening[uid] = done.future;
      unawaited(_openAndShow(uid, done));
    }
    return _inTime(opening, () => _wanted == uid);
  }

  /// Opens [uid]'s file and shows it if he is still the owner wanted, then
  /// completes [done], the future every ask for him shares meanwhile.
  Future<void> _openAndShow(String uid, Completer<void> done) async {
    // Each ask for him is answered by the open it shares only while that
    // open can still show his file: once it is found to be unwanted, it is
    // no longer shared, and the next ask opens his file afresh (H1).
    void unshare() {
      if (identical(_opening[uid], done.future)) _opening.remove(uid);
    }

    try {
      // His file, taken away before, is closed before it is opened again.
      await _closing[uid];
      if (_wanted != uid) {
        // The session moved on while that close was waited for: his file
        // is not opened behind it. The next ask for him opens it afresh.
        unshare();
        done.complete();
        return;
      }
      final LocalStore opened;
      try {
        opened = await ref.read(accountStoreOpenerProvider)(uid);
      } catch (_) {
        if (_wanted == uid) {
          ref.read(storeStatusProvider.notifier).set(StoreStatus.failed);
        }
        rethrow;
      }
      if (_wanted != uid) {
        // The session moved on while this file opened: it is never shown.
        // Its close is recorded as a close of his file, so an ask for him
        // that comes before it ends opens his file again only after it.
        unshare();
        late final Future<void> closing;
        closing = _close(opened).whenComplete(() {
          if (identical(_closing[uid], closing)) _closing.remove(uid);
        });
        _closing[uid] = closing;
        await closing;
        done.complete();
        return;
      }
      state = opened;
      ref.read(storeStatusProvider.notifier).set(StoreStatus.ready);
      done.complete();
    } catch (error, stack) {
      done.completeError(error, stack);
    } finally {
      unshare();
    }
  }

  /// Shows the phone's signed-out profile again, after a session ended. His
  /// file is closed and stays on the phone; an open of it still under way
  /// is never shown. Throws if the profile cannot be opened; the status is
  /// then failed, and the app offers to try again.
  Future<void> showProfile() {
    _wanted = null;
    if (!isAccountOwner(state.ownerId) &&
        ref.read(storeStatusProvider) == StoreStatus.ready) {
      return Future<void>.value();
    }
    _takeAway();
    return _inTime(_openAndShowProfile(), () => _wanted == null);
  }

  Future<void> _openAndShowProfile() async {
    final LocalStore profile;
    try {
      // Asks at once share one open of the profile's file.
      profile = _profile ??= await (_openingProfile ??= ref
          .read(profileStoreOpenerProvider)()
          .whenComplete(() => _openingProfile = null));
    } catch (_) {
      if (_wanted == null) {
        ref.read(storeStatusProvider.notifier).set(StoreStatus.failed);
      }
      rethrow;
    }
    if (_wanted != null) return;
    state = profile;
    ref.read(storeStatusProvider.notifier).set(StoreStatus.ready);
  }

  /// Takes the shown store away at once: an empty store that keeps nothing
  /// stands in its place until the next one is ready. An account's store
  /// taken away is closed once nothing holds it.
  void _takeAway() {
    ref.read(storeStatusProvider.notifier).set(StoreStatus.opening);
    final previous = state;
    if (previous.ownerId == _placeholderOwner) return;
    state = LocalStore.inMemory(ownerId: _placeholderOwner);
    if (!isAccountOwner(previous.ownerId)) return;
    final uid = previous.ownerId;
    late final Future<void> closing;
    closing = _close(previous).whenComplete(() {
      if (identical(_closing[uid], closing)) _closing.remove(uid);
    });
    _closing[uid] = closing;
  }

  static const String _placeholderOwner = nobodyOwner;

  /// The owner of the store shown while nobody's file may be shown: while
  /// a new owner's file opens, and at a start whose session kept moving
  /// (H3). It starts with `local-`, so it is never an account.
  static const String nobodyOwner = 'local-nobody';

  /// Closes [store] once nothing holds it.
  Future<void> _close(LocalStore store) async {
    if (_holds.containsKey(store)) {
      await (_freed[store] ??= Completer<void>()).future;
    }
    try {
      await store.close();
    } catch (_) {
      // Closing a file that is already closed, or that cannot be, changes
      // nothing shown.
    }
  }
}

/// His file, or one read or write of it, did not answer in time.
class StoreStalled implements Exception {
  const StoreStalled();

  @override
  String toString() => 'StoreStalled';
}
