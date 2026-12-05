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
---

## Question

The prototype closes a week's challenges on Sunday at 8:00 in the morning, Arizona time, and checks it against the phone's own clock, which a man can change. `seed/weekly-challenges.json` proposes a week from Monday 12:00 AM to Sunday 11:59 PM. The proposed contract FNS-013 has the server refuse a late attempt whatever the phone says. What a board period is, is parked for S4b (B18), and so is how late an event may arrive (B7). When does a week's challenge close, and for whom?

- **A.** One time for every group, by the clock of the server: Sunday 8:00 AM Arizona time, as the prototype does. Claude's pick.
- **B.** A time the owner of each group sets, by the clock of the server.
- **C.** As A, and an attempt whose video was recorded before the close still counts if it arrives up to a day later.

**Why A:** one clear time, checked by the server, that the men in the pilot already keep.

**A in full.** He sees "Closes Sunday 8:00 AM Arizona time" and, after it, a plain refusal. It costs a server check against the server's clock, and a test with the phone's clock set back. Later, a group in another time zone gets an odd hour. No privacy, safety or licence consequence. Scoring: a late attempt is not scored.

**B in full.** He sees his group's own closing time. It costs a setting for the owner and its rules. Later, groups close at different times, which matters if groups are ever compared. No privacy, safety or licence consequence.

**C in full.** He sees A, and a late upload with an earlier recording still counts. It costs A, and reading a video's recording time, which a phone can set wrong. Later, the server trusts a time the phone gives. No privacy or licence consequence. Scoring: more men count; a little less certainty.

## Answer

Not answered yet.

## Consequences

What waits on it: "The server rejects a submission after the deadline" on the challenges screen in the Atlas and the deadline part of the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. It does not decide the board period (S4b, B18) or late events in general (B7), and does not approve FNS-013.

## Source

The prototype v254 (`chalDeadline`, `chalIsOpen`, `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; `seed/weekly-challenges.json` (`weekRunsFrom`, `weekRunsTo`, marked proposed); the S4b stub (FNS-006) for B7 and B18. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.
