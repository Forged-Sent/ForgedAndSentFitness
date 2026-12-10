import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

/// The store the app started with: the signed-out profile's file, or the
/// file of the man whose session the phone restored. `main` opens it before
/// the first frame; tests supply their own.
final startupStoreProvider = Provider<LocalStore>(
  (ref) => throw StateError('startupStoreProvider was not given a store.'),
);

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
  StoreStatus build() => StoreStatus.ready;

  void set(StoreStatus status) => state = status;
}

/// The one place that moves the app from one owner's store to another's.
///
/// Every change of owner names the owner wanted. An open that finishes for
/// an owner no longer wanted is closed and never shown, so a slow open of
/// one man's file can never be shown after the session moved on. Two asks
/// for the same owner share one open, so his file is never opened twice.
class ActiveStore extends Notifier<LocalStore> {
  LocalStore? _profile;

  /// The owner the latest call asked for: an account's uid, or null for
  /// the signed-out profile.
  String? _wanted;

  /// The open under way, and for whom.
  String? _openingUid;
  Future<LocalStore>? _opening;

  @override
  LocalStore build() {
    final start = ref.watch(startupStoreProvider);
    if (!isAccountOwner(start.ownerId)) _profile = start;
    _wanted = isAccountOwner(start.ownerId) ? start.ownerId : null;
    return start;
  }

  /// A signed-out profile's id starts with `local-`; any other owner is an
  /// account, named by its uid.
  static bool isAccountOwner(String ownerId) => !ownerId.startsWith('local-');

  /// Shows [uid]'s own file: opened, or made if this is his first sign-in on
  /// this phone. Nothing of the profile's file comes with it (adoption is
  /// slice 5's). Throws if it cannot be opened; the status is then failed.
  Future<void> showAccount(String uid) async {
    _wanted = uid;
    if (state.ownerId == uid &&
        ref.read(storeStatusProvider) == StoreStatus.ready) {
      return;
    }
    final previous = state;
    _hide(previous);
    await _closeIfAccount(previous);
    final LocalStore opened;
    try {
      opened = await _open(uid);
    } catch (_) {
      if (_wanted == uid) {
        ref.read(storeStatusProvider.notifier).set(StoreStatus.failed);
      }
      rethrow;
    }
    if (_wanted != uid) {
      // The session moved on while this file opened: it is never shown.
      if (!identical(opened, state)) await opened.close();
      return;
    }
    if (identical(opened, state)) return;
    state = opened;
    ref.read(storeStatusProvider.notifier).set(StoreStatus.ready);
  }

  /// Shows the phone's signed-out profile again, after a session ended. His
  /// file is closed and stays on the phone; an open of it still under way
  /// is never shown.
  Future<void> showProfile() async {
    _wanted = null;
    final previous = state;
    if (!isAccountOwner(previous.ownerId) &&
        ref.read(storeStatusProvider) == StoreStatus.ready) {
      return;
    }
    _hide(previous);
    await _closeIfAccount(previous);
    final profile = _profile ??= await ref.read(profileStoreOpenerProvider)();
    if (_wanted != null) return;
    state = profile;
    ref.read(storeStatusProvider.notifier).set(StoreStatus.ready);
  }

  /// Takes the shown store away at once: an empty store that keeps nothing
  /// stands in its place until the next one is ready.
  void _hide(LocalStore previous) {
    ref.read(storeStatusProvider.notifier).set(StoreStatus.opening);
    if (previous.ownerId != _placeholderOwner) {
      state = LocalStore.inMemory(ownerId: _placeholderOwner);
    }
  }

  static const String _placeholderOwner = 'local-nobody';

  Future<LocalStore> _open(String uid) {
    if (_openingUid == uid && _opening != null) return _opening!;
    _openingUid = uid;
    final opening = ref.read(accountStoreOpenerProvider)(uid);
    _opening = opening;
    return opening.whenComplete(() {
      if (identical(_opening, opening)) {
        _opening = null;
        _openingUid = null;
      }
    });
  }

  Future<void> _closeIfAccount(LocalStore store) async {
    if (!isAccountOwner(store.ownerId) || store.ownerId == _placeholderOwner) {
      return;
    }
    try {
      await store.close();
    } catch (_) {
      // Closing a file that is already closed, or that cannot be, changes
      // nothing shown.
    }
  }
}
