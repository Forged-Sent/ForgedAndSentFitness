import '../../../core/local_date.dart';

const sitOutDays = 7;
const sitOutWindowDays = 90;
const sitOutMaxStarts = 2;

enum SitOutBlock { active, backToBack, limit, earlierDate }

/// A confirmed start counts even if he came back that same day. The day
/// he comes back is the first unprotected day.
class SitOutSpan {
  const SitOutSpan(this.start, {this.returnedOn});

  final LocalDate start;
  final LocalDate? returnedOn;

  LocalDate get endExclusive => returnedOn ?? start.addDays(sitOutDays);

  bool covers(LocalDate day) =>
      day.compareTo(start) >= 0 && day.compareTo(endExclusive) < 0;
}

/// The member's private, ordered list of confirmed starts. Earlier spans
/// still matter to a long streak after they age out of the start limit.
class SitOutHistory {
  const SitOutHistory._(this.spans);

  static const empty = SitOutHistory._(<SitOutSpan>[]);

  /// Reads already stored spans. Rejects impossible histories so a damaged
  /// value cannot silently reset start limits or hold a streak indefinitely.
  factory SitOutHistory.fromSpans(List<SitOutSpan> spans) {
    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      final returned = span.returnedOn;
      if ((returned != null &&
              (returned.compareTo(span.start) < 0 ||
                  returned.compareTo(span.start.addDays(sitOutDays)) >= 0)) ||
          (i > 0 && span.start.compareTo(spans[i - 1].endExclusive) <= 0) ||
          (i >= sitOutMaxStarts &&
              spans[i - sitOutMaxStarts].start.compareTo(
                    span.start.addDays(-sitOutWindowDays),
                  ) >
                  0)) {
        throw const FormatException('Invalid sit-out history.');
      }
    }
    return SitOutHistory._(List<SitOutSpan>.unmodifiable(spans));
  }

  final List<SitOutSpan> spans;

  bool covers(LocalDate day) => spans.any((span) => span.covers(day));

  SitOutSpan? activeOn(LocalDate day) {
    final latest = spans.lastOrNull;
    // A clock rollback never reopens a span that was explicitly ended.
    return latest != null && latest.returnedOn == null && latest.covers(day)
        ? latest
        : null;
  }

  SitOutBlock? blockOn(LocalDate day) {
    final latest = spans.lastOrNull;
    if (latest == null) return null;
    if (day.compareTo(latest.returnedOn ?? latest.start) < 0) {
      return SitOutBlock.earlierDate;
    }
    if (activeOn(day) != null) return SitOutBlock.active;
    if (day.compareTo(latest.endExclusive) <= 0) {
      return SitOutBlock.backToBack;
    }
    final cutoff = day.addDays(-sitOutWindowDays);
    final recent = spans.where((span) => span.start.compareTo(cutoff) > 0);
    return recent.length >= sitOutMaxStarts ? SitOutBlock.limit : null;
  }

  SitOutHistory? startOn(LocalDate day) => blockOn(day) == null
      ? SitOutHistory._(
          List<SitOutSpan>.unmodifiable([...spans, SitOutSpan(day)]),
        )
      : null;

  SitOutHistory? returnOn(LocalDate day, {required LocalDate expectedStart}) {
    if (activeOn(day)?.start != expectedStart) return null;
    return SitOutHistory._(
      List<SitOutSpan>.unmodifiable([
        ...spans.take(spans.length - 1),
        SitOutSpan(expectedStart, returnedOn: day),
      ]),
    );
  }
}
