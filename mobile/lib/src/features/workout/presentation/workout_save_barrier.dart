/// Tracks when this page has heard every answer to its writes.
///
/// The repository queue owns persistence. An answer can report failure, so
/// callers must still inspect failed changes before acting on stored values.
final class WorkoutSaveBarrier {
  Future<void> _answers = Future<void>.value();
  int _revision = 0;

  void track(Future<void> answer) {
    _revision++;
    _answers = _answers.then((_) => answer);
  }

  /// Wait for local answers and the shared queue, including an earlier page.
  /// If someone edits during either wait, drain the new writes as well.
  Future<int> settle(Future<void> Function() drain) async {
    int revision;
    do {
      revision = _revision;
      await _answers;
      await drain();
    } while (changedSince(revision));
    return revision;
  }

  /// A read started at [revision] must be repeated if another edit arrived.
  bool changedSince(int revision) => revision != _revision;
}
