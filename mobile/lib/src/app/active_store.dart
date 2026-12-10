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

/// The store of whoever the phone shows now.
///
/// Every repository the screens use is made from this store, through
/// `localStoreProvider`. When it changes, each provider that read the old
/// store is thrown away and made again from the new one, so nothing that
/// held one owner's data is left for the next (architecture 5.7).
final activeStoreProvider = NotifierProvider<ActiveStore, LocalStore>(
  ActiveStore.new,
);

class ActiveStore extends Notifier<LocalStore> {
  /// The stores this notifier opened itself, which it closes when it moves
  /// away from them. The store it started with is closed only when it is
  /// an account's: the signed-out profile's is opened once and kept.
  final Map<String, LocalStore> _opened = <String, LocalStore>{};

  LocalStore? _profile;

  @override
  LocalStore build() {
    final start = ref.watch(startupStoreProvider);
    if (!isAccountOwner(start.ownerId)) _profile = start;
    return start;
  }

  /// A signed-out profile's id starts with `local-`; any other owner is an
  /// account, named by its uid.
  static bool isAccountOwner(String ownerId) => !ownerId.startsWith('local-');

  /// Shows [uid]'s own file: opened, or made if this is his first sign-in on
  /// this phone. Nothing of the profile's file comes with it (adoption is
  /// slice 5's). Does nothing if his file is already shown.
  Future<void> showAccount(String uid) async {
    if (state.ownerId == uid) return;
    final opened = await ref.read(accountStoreOpenerProvider)(uid);
    final previous = state;
    _opened[uid] = opened;
    state = opened;
    await _closeIfAccount(previous);
  }

  /// Shows the phone's signed-out profile again, after a session ended.
  /// His file is closed and stays on the phone.
  Future<void> showProfile() async {
    if (!isAccountOwner(state.ownerId)) return;
    final profile = _profile ??= await ref.read(profileStoreOpenerProvider)();
    final previous = state;
    state = profile;
    await _closeIfAccount(previous);
  }

  Future<void> _closeIfAccount(LocalStore store) async {
    if (!isAccountOwner(store.ownerId)) return;
    _opened.remove(store.ownerId);
    await store.close();
  }
}
