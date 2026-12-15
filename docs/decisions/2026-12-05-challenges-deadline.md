---
kind: decision
decision_id: 2026-12-05-challenges-deadline
title: When does a weekly challenge close, and for whom?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-013 (weekly challenges)
affects: FNS-013, FNS-006
supersedes: none
atlas_item: c-challenges-deadline
code: Challenges-Q2
---

## Question

The prototype closes a week's challenges on Sunday at 8:00 in the morning, Arizona time, and checks it against the phone's own clock, which a man can change. `seed/weekly-challenges.json` proposes a week from Monday 12:00 AM to Sunday 11:59 PM. The proposed contract FNS-013 has the server refuse a late attempt whatever the phone says. What a board period is, is parked for S4b (B18), and so is how late an event may arrive (B7). When does a week's challenge close, and for whom?

- **A.** One time for every group, by the clock of the server: Sunday 8:00 AM Arizona time, as the prototype does. Claude's pick.
- **B.** A time the owner of each group sets, by the clock of the server.
- **C.** As A, and an attempt the server receives within one hour after the close still counts.

**Why A:** one clear time, checked by the server, the cutoff the prototype already uses.

**A in full.** He sees "Closes Sunday 8:00 AM Arizona time" and, after it, a plain refusal. It costs a server check against the server's clock, and a test with the phone's clock set back. Later, a group in another time zone gets an odd hour. No privacy, safety or licence consequence. Scoring: a late attempt is not scored.

**Pros of A:** One clear time, checked by the server · As the prototype already uses.

**Cons of A:** Groups in other time zones get an odd hour.

**B in full.** He sees his group's own closing time. It costs a setting for the owner and its rules. Later, groups close at different times, which matters if groups are ever compared. No privacy, safety or licence consequence.

**Pros of B:** Each group picks its own time.

**Cons of B:** A setting and rules to build · Groups close at different times.

**C in full.** He sees A, and an attempt that arrives in the hour after the close still counts, by the server's clock. It costs A and a second time in the server check. Later, the real close is an hour later than the one shown. No privacy or licence consequence. Scoring: a little more room for a man with a weak signal.

**Pros of C:** A little room for a weak signal.

**Cons of C:** The real close is an hour after the one shown.

## Answer

Not answered yet.

## Consequences

What waits on it: "The server rejects a submission after the deadline" on the challenges screen in the Atlas and the deadline part of the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. It does not decide the board period (S4b, B18) or late events in general (B7), and does not approve FNS-013.

## Source

The prototype v254 (`chalDeadline`, `chalIsOpen`, `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; `seed/weekly-challenges.json` (`weekRunsFrom`, `weekRunsTo`, marked proposed); the S4b stub (FNS-006) for B7 and B18. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.
