import '../../../core/local_date.dart';
import '../../devotional/domain/devotional.dart';

/// One line for a day on which every box he could check is checked, and the
/// reference of the verse that stands under it.
typedef FullDayLine = ({String line, String reference});

/// The prototype's lines for a full day (`MISSION_DONE` in v254), with the
/// references of their verses as the bundled readings write them. The words
/// of a verse are never here: they come from the bundled scripture.
///
/// Three of the prototype's eight are left out. Two have a verse whose BSB
/// text is not bundled (1 Corinthians 16:13 and Galatians 6:9). The third
/// says he trained his body and stood with his brothers, which a rest day,
/// and an app without Rally, cannot say.
const List<FullDayLine> fullDayLines = <FullDayLine>[
  (
    line:
        'Mission complete. You didn\u2019t negotiate with yourself today. You '
        'did the work. Stand tall.',
    reference: '1 Corinthians 9:27',
  ),
  (
    line: 'All of it, done. Discipline won today, and you led from the front.',
    reference: 'Colossians 3:23\u201324',
  ),
  (line: 'Full effort, every box.', reference: 'Proverbs 27:17'),
  (
    line:
        'You kept your word to yourself today. A man who keeps the small '
        'promises can be trusted with the big ones.',
    reference: 'Luke 16:10',
  ),
  (
    line:
        'The hard thing is done, and you did it. Strong today, stronger '
        'tomorrow.',
    reference: 'Joshua 1:9',
  ),
];

/// The line for [date]: one a day, in order, then from the start again. Days
/// are counted on from one year to the next, so December 31 and January 1
/// never share one.
FullDayLine fullDayLineFor(LocalDate date) {
  final days = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(2026)).inDays;
  return fullDayLines[days % fullDayLines.length];
}

/// The bundled reading that carries the verse [reference], or null.
Devotional? readingWithVerse(Iterable<Devotional> readings, String reference) {
  for (final reading in readings) {
    if (reading.reference == reference) return reading;
  }
  return null;
}
