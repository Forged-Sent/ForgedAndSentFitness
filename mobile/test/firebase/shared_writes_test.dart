import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/firebase/shared_writes.dart';

/// H2 of pull request 172: a write of his agreement record that timed out
/// stays queued in Firestore's client. A second write of the same record
/// must not be queued beside it: a retry waits for the write already on
/// its way, so a later read-back never sees a write of this phone pending
/// while the server already holds the record.
void main() {
  test('a retry while the first write is on its way makes no second write, '
      'and both answers come from that one write', () async {
    final writes = SharedWrites();
    var calls = 0;
    final server = Completer<void>();
    Future<void> write() {
      calls++;
      return server.future;
    }

    // The caller gives up waiting; the write stays queued.
    await expectLater(
      writes.run('man1/v1', write).timeout(Duration.zero),
      throwsA(isA<TimeoutException>()),
    );
    final retry = writes.run('man1/v1', write);
    expect(calls, 1);
    server.complete();
    await retry;
    expect(calls, 1);
  });

  test('once the write has ended, a new one can be made; another record is '
      'never held up by this one', () async {
    final writes = SharedWrites();
    var calls = 0;
    await writes.run('man1/v1', () async => calls++);
    await writes.run('man1/v1', () async => calls++);
    expect(calls, 2);

    final held = Completer<void>();
    final first = writes.run('man1/v1', () => held.future);
    await writes.run('man1/v2', () async => calls++);
    await writes.run('man2/v1', () async => calls++);
    expect(calls, 4);
    held.complete();
    await first;
  });

  test('a write that fails gives the same error to every caller that waited '
      'for it, and is not kept', () async {
    final writes = SharedWrites();
    final server = Completer<void>();
    var calls = 0;
    Future<void> write() {
      calls++;
      return server.future;
    }

    final a = writes.run('man1/v1', write);
    final b = writes.run('man1/v1', write);
    server.completeError(StateError('denied'));
    await expectLater(a, throwsStateError);
    await expectLater(b, throwsStateError);
    await writes.run('man1/v1', () async => calls++);
    expect(calls, 2);
  });
}
