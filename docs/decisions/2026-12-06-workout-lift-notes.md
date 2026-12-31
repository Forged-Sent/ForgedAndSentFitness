---
kind: decision
decision_id: 2026-12-06-workout-lift-notes
title: Can he keep a note on a lift for next time, and where is it kept?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004, FNS-005
supersedes: none
atlas_item: c-workout-notes
code: Workout-Q14
option: A
proposed_by: sfcsmithc-afk
answer_number: 248
updated: FNS-004, FNS-005, docs/architecture/SYSTEM.md
---

## Question

The workout page has no place for words. In the prototype each lift has "+ Add a note for next time", up to 280 characters, whose hint asks "How did it feel? Sleep, pain, energy. Shows next time you do this lift."; the note stands under "Last time" when he next does that lift. A note is his own free text. The journal is kept on the phone and never sent to a server (Q8, FNS-003). The proposed S4a contract (FNS-005) sends finished workouts to his own account, and what it sends is its open record `2026-11-30-s4a-w1-two-phones-change-one-workout`. The maintainer has ruled that pain reports and symptoms stay on the device (quoted in FNS-007 and FNS-008, proposed in pull request #109). Can he keep a note on a lift for next time, and where is it kept?

- **A.** A short note per lift, kept on his phone only and never sent with his workouts, shown beside that lift next time; its hint does not ask about sleep, pain or energy. Claude's pick.
- **B.** No separate note: a note for next time is written into his private journal as an entry about that lift, and the newest one stands under last time.
- **C.** No notes in the first release.

**Why A:** a note is free text that can say anything about his body, so it stays on the phone apart from everything that could be sent, and he still gets the reminder he wrote for himself.

**A in full.** He sees "Add a note for next time" under a lift, a small box, and his note under "Last time" the next time. It costs a small to medium slice: a note table by movement apart from the workout tables (so a later sync of workouts cannot carry it), the box, the line and tests, including that no note reaches a log line. Later, whether a note is in any export is decided with the export of his data (Q8), not here; until then it is in none, and it is erased with his data. Privacy: what he writes stays on the phone and is never sent with a workout (FNS-005), shared or scored; the hint does not invite health details, though he may write them. No scoring or licence consequence.

**Pros of A:** He gets the reminder he wrote · Free text about his body stays on the phone, apart from anything sent.

**Cons of A:** Small to medium slice with its own table.

**B in full.** He sees "Note for next time" under a lift, which opens a journal entry that names the lift, and his newest such entry under "Last time". It costs a small slice: a way into the journal with the lift's name, and a lookup of his newest entry for that lift, with no table of its own. Later, the notes follow every journal rule (FNS-003): on the phone only, the journal's export and erase, and its encryption when that comes. Privacy: as the journal; never sent, shared or scored. No safety, scoring or licence consequence.

**Pros of B:** Small slice · Notes follow every journal rule.

**Cons of B:** Lift notes mix into his journal.

**C in full.** He sees no note. It costs nothing. Later, the note can be added on its own. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** No note for next time.

## Answer

**A.** A short note per lift, kept on his phone only and never sent with his workouts, shown beside that lift next time; its hint does not ask about sleep, pain or energy.

Proposed by sfcsmithc-afk in [answer 248](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/248). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the lift-notes part of the "Lift notes and history" item of the workout page, in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-workout-notes`. A lift's history (every earlier day he did it, newest first) is proposed in that section and does not wait on this.

This record does not decide what S4a sends of a workout (FNS-005, record W1) or the journal (FNS-003), and it does not approve the section.

## Source

Q8 on the Decisions page; FNS-003; FNS-005 and its open record W1; the maintainer's rule on pain reports as FNS-007 and FNS-008 quote it (pull request #109); the prototype v254 (`liftNoteEl`, `openLiftHistory` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 248](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/248), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
