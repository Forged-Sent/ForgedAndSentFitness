import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/active_store.dart';
import '../../../app/local_store.dart';
import '../../terms/application/terms_gate.dart';
import 'session.dart';

/// The gate the sync worker asks before each thing it sends (FNS-005,
/// "Sign-in and the session"; K50, K71, K76, K90). The worker comes with
/// slice 6; it reads no agreement and no note itself.
final sendGateProvider = Provider<SendGate>(SendGate.new);

/// Open only while his own file, the one the app shows, says that his
/// account's agreement to the current terms is on record and nothing of it
/// is outstanding: no note that a record is owed, and no mark that his
/// account must agree again (record
/// `2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`,
/// choice A). It is read afresh for every send.
///
/// Sends and notes take turns on a file. So a send is let through and
/// handed to Firestore in one step: a note written before it is let
/// through stops it, and a note written after waits until it is handed
/// over, and stops every later one.
class SendGate {
  SendGate(this._ref);

  final Ref _ref;

  /// The last turn taken on each file.
  final Map<LocalStore, Future<void>> _turns =
      Map<LocalStore, Future<void>>.identity();

  /// Runs [handOff], which gives one send of the owner of [store] to
  /// Firestore, if the gate is open, and says whether it ran. [handOff] is
  /// not waited for: it starts the send and returns, and the worker follows
  /// the server's answer itself. So a send that is never answered holds up
  /// no note and keeps no file open. What it throws is thrown here.
  Future<bool> admit(LocalStore store, void Function() handOff) =>
      _inTurn(store, () async {
        if (!await _shows(store)) return false;
        // Nothing may come between this look and the hand-off: the session,
        // or the file the app shows, may have changed while his file was
        // read. There is no await from here on.
        if (!_isHisNow(store)) return false;
        handOff();
        return true;
      });

  /// Runs [write], which notes in [store] that a record of his agreement is
  /// owed, once every send let through has been handed over.
  Future<void> close(LocalStore store, Future<void> Function() write) =>
      _inTurn(store, () => _stores.within(store, write));

  /// Whether [store]'s file shows an agreement to the current terms on
  /// record and nothing of one outstanding. A file that cannot be read, or
  /// does not answer in time, shows none.
  Future<bool> _shows(LocalStore store) async {
    try {
      return await _stores.within(
        store,
        () async =>
            (await store.settings.owedAgreements()).isEmpty &&
            !await store.settings.mustAgreeAgain() &&
            await store.settings.recordedAgreement() ==
                _ref.read(termsVersionProvider),
      );
    } catch (_) {
      return false;
    }
  }

  /// Whether the owner of [store] is the man signed in and [store] the file
  /// the app shows, at this very moment.
  bool _isHisNow(LocalStore store) {
    final now = _ref.read(sessionRepositoryProvider).current;
    return now is SignedIn &&
        now.uid == store.ownerId &&
        _stores.isShownAndReady(store);
  }

  ActiveStore get _stores => _ref.read(activeStoreProvider.notifier);

  Future<T> _inTurn<T>(LocalStore store, Future<T> Function() work) {
    final before = _turns[store] ?? Future<void>.value();
    final result = _stores.hold(store, () => before.then((_) => work()));
    late final Future<void> turn;
    turn = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_turns[store], turn)) _turns.remove(store);
    });
    _turns[store] = turn;
    return result;
  }
}
