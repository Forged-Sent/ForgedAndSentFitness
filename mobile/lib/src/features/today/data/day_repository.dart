import '../../../core/local_date.dart';
import '../domain/completion_event.dart';

/// The boundary between Today and wherever the day's boxes are kept.
///
/// Plain Dart. The app uses the Drift implementation on a phone and the
/// in-memory one in the web preview and in widget tests. Nothing here, and
/// nothing behind it, talks to Firebase.
abstract interface class DayRepository {
  /// Whether what is recorded survives closing the app. False only for the
  /// in-memory store, and the screen says so.
  bool get durable;

  /// One owner's boxes on one local day: the current state at once, then
  /// again after every change.
  Stream<DayRecord> watchDay(String ownerId, LocalDate day);

  /// One owner's boxes on one local day as they are stored at this moment,
  /// each as rule R2 has worked it out: one read.
  ///
  /// For a check that has to see every change already stored, such as
  /// whether the day is still full. Whoever listens to [watchDay] hears of a
  /// change a moment after it is stored, so what he last heard can be a
  /// change behind; and the event stored last is not always the one that
  /// counts.
  Future<DayRecord> readDay(String ownerId, LocalDate day);

  /// For every day that has a done box, the items done on it. The streak is
  /// worked out from this.
  Stream<Map<LocalDate, Set<String>>> watchDoneByDay(String ownerId);

  /// Stores [event], a tap on this phone, and updates its day's state in one
  /// transaction.
  ///
  /// An event whose id is already stored changes nothing. An event whose
  /// target is the state the box already has is not stored. The tap is
  /// stored as replacing the event that sets the box at the moment of the
  /// write, whatever [CompletionEvent.replacesEventId] it was prepared with,
  /// and its chain length is one more than that event's, or 1 (rule R2),
  /// so it is the box's winner and takes effect. Fails, storing nothing, if
  /// its id is not a lowercase UUID: R2 would never count such an event.
  ///
  /// With [alsoInState] an event that asks for done is stored too when the
  /// box is done already. It then replaces nothing and starts a chain of its
  /// own: under R2 an event that replaces one asking for the same thing is
  /// rejected, and a first event that asks for done is confirmed. It is for
  /// the finish of a workout: a day can hold more than one, each is sent
  /// only once its own finish event is, and an event that was never stored
  /// would hold it back for good.
  Future<RecordOutcome> record(
    CompletionEvent event, {
    bool alsoInState = false,
  });

  /// Stores [events] that came from elsewhere (his other phones, through
  /// the download S4a slice 8 builds), each with the chain length it
  /// carries, and in the same transaction works out under rule R2 the state
  /// of every event that could have changed: each one stored now, every
  /// held event that names one of them as replaced, whatever its owner,
  /// date or item (H4), and every event whose chain leads back to those;
  /// then writes the day state of each box whose events changed. An event
  /// whose id is already stored is left as it is, and one whose id is not a
  /// lowercase UUID is not stored: R2 lets it count for nothing. Returns how
  /// many were stored. Nothing calls this yet but the tests.
  ///
  /// [ownerId] is the owner whose events these are: a batch that holds an
  /// event of any other owner is refused whole, with an [ArgumentError], and
  /// nothing of it is stored.
  Future<int> storeArrived(String ownerId, List<CompletionEvent> events);

  /// Every stored event for one box on one day, oldest first. Today asks
  /// it whether a box is still checked, and when a workout was finished.
  Future<List<CompletionEvent>> eventsFor(
    String ownerId,
    LocalDate day,
    String item,
  );
}
