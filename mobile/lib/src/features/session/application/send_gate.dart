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

/// Open only while his own file shows that his account's agreement to the
/// current terms is on record and nothing of it is outstanding: no note that a record is owed,
/// and no mark that his account must agree again (record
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
  /// Firestore, if the gate is open, and says whether it ran. [handOff]
  /// ends when the send is handed over, not when the server answers: the
  /// gate stays shut to notes until then. What it throws is thrown here.
  Future<bool> admit(LocalStore store, Future<void> Function() handOff) =>
      _inTurn(store, () async {
        if (!await _isOpen(store)) return false;
        await handOff();
        return true;
      });

  /// Runs [write], which notes in [store] that a record of his agreement is
  /// owed, once every send let through has been handed over.
  Future<void> close(LocalStore store, Future<void> Function() write) =>
      _inTurn(store, write);

  Future<bool> _isOpen(LocalStore store) async {
    final bool clear;
    try {
      clear =
          await store.settings.owedAgreement() == null &&
          !await store.settings.mustAgreeAgain() &&
          await store.settings.recordedAgreement() ==
              _ref.read(termsVersionProvider);
    } catch (_) {
      // A file that cannot be read shows no agreement.
      return false;
    }
    // Asked last: the session may have changed while his file was read.
    final now = _ref.read(sessionRepositoryProvider).current;
    return clear && now is SignedIn && now.uid == store.ownerId;
  }

  Future<T> _inTurn<T>(LocalStore store, Future<T> Function() work) {
    final before = _turns[store] ?? Future<void>.value();
    final result = _ref
        .read(activeStoreProvider.notifier)
        .hold(store, () => before.then((_) => work()));
    late final Future<void> turn;
    turn = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_turns[store], turn)) _turns.remove(store);
    });
    _turns[store] = turn;
    return result;
  }
}
