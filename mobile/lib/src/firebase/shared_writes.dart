/// One write in flight per key, shared by every caller that asks for it
/// while it is on its way.
///
/// A Firestore write that the caller stops waiting for (it timed out) is
/// not cancelled: the client keeps it queued and sends it when the server
/// can be reached. A retry that made a second write of the same document
/// beside it could find, on reading back, a write of this phone still
/// pending though the server already held the first (H2 of pull request
/// 172). So a retry waits for the write already on its way instead, and a
/// new write is made only once that one has ended, whatever it ended with.
class SharedWrites {
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  /// The write for [key] already on its way, or [write] started now.
  Future<void> run(String key, Future<void> Function() write) {
    final pending = _inFlight[key];
    if (pending != null) return pending;
    late final Future<void> started;
    started = write();
    _inFlight[key] = started;
    started.then<void>(
      (_) => _forget(key, started),
      onError: (Object _) => _forget(key, started),
    );
    return started;
  }

  void _forget(String key, Future<void> write) {
    if (identical(_inFlight[key], write)) _inFlight.remove(key);
  }
}
