import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_save_barrier.dart';

void main() {
  test('waits for local answers and writes from an earlier page', () async {
    final barrier = WorkoutSaveBarrier();
    final local = Completer<void>();
    final earlier = Completer<void>();
    final draining = Completer<void>();
    barrier.track(local.future);
    final result = barrier.settle(() {
      draining.complete();
      return earlier.future;
    });
    await Future<void>.delayed(Duration.zero);
    expect(draining.isCompleted, isFalse);
    local.complete();
    await draining.future;
    var ready = false;
    final observed = result.then((_) => ready = true);
    await Future<void>.delayed(Duration.zero);
    expect(ready, isFalse);
    earlier.complete();
    await observed;
    expect(barrier.changedSince(await result), isFalse);
  });

  test('rechecks the queue when another edit arrives while waiting', () async {
    final barrier = WorkoutSaveBarrier();
    final firstDrain = Completer<void>();
    final nextEdit = Completer<void>();
    var attempts = 0;
    final result = barrier.settle(() async {
      if (++attempts == 1) {
        barrier.track(nextEdit.future);
        firstDrain.complete();
      }
    });
    await firstDrain.future;
    await Future<void>.delayed(Duration.zero);
    expect(attempts, 1);
    nextEdit.complete();
    final snapshot = await result;
    expect(attempts, 2);
    expect(barrier.changedSince(snapshot), isFalse);
    barrier.track(Future<void>.value());
    expect(barrier.changedSince(snapshot), isTrue);
  });

  test('a storage exception cannot be treated as a settled write', () async {
    final barrier = WorkoutSaveBarrier();
    await expectLater(
      barrier.settle(() async => throw StateError('storage')),
      throwsStateError,
    );
  });
}
