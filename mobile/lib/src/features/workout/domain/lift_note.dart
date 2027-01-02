/// Matches the original note box and the app's other private text fields.
const int maxLiftNoteLength = 280;

/// Private words. Keep the text out of diagnostics, including those of a
/// generated database companion that contains this value.
class LiftNoteText {
  const LiftNoteText(this.value);

  final String value;

  @override
  String toString() => 'LiftNoteText(redacted)';
}

/// One reminder for a member's movement. The source identifies the editor
/// session and keeps newer reminders out of an earlier open workout.
///
/// A cleared reminder keeps its source and change id with an empty body, so
/// an earlier workout or a replayed write cannot bring the words back.
class LiftNote {
  const LiftNote({
    required this.ownerId,
    required this.movementId,
    required this.sessionId,
    required this.sessionStartedAtUtcMs,
    required this.changeId,
    required this.body,
  });

  final String ownerId;
  final String movementId;
  final String sessionId;

  /// The source workout's note order, used only to compare workouts. It is
  /// the workout's start unless the phone's clock had gone back, when it is
  /// a later value. Never show it as a time: the workout keeps its real start.
  final int sessionStartedAtUtcMs;
  final String changeId;
  final LiftNoteText body;

  /// True when the member removed the words. Only the revision is left.
  bool get cleared => body.value.isEmpty;
}

/// Storage errors may contain the text that was being written. Only this
/// fixed error leaves the note repository.
class LiftNoteStoreFailure implements Exception {
  const LiftNoteStoreFailure();

  @override
  String toString() => 'The lift note store could not be reached.';
}
