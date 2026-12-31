---
kind: decision
decision_id: 2026-12-30-journal-after-a-save-from-a-workout
title: After he saves an entry begun from a finished workout, where is he?
status: open
decided_on:
decided_by: maintainer
recorded_from: the Codex review of pull request 392 on 2026-12-30
affects: FNS-003, FNS-004
supersedes: none
---

## Question

A finished workout's summary offers "Write about this workout", which opens a new private entry (record `2026-12-06-journal-write-about-a-workout`, decided). That record does not say where he is after he saves. An entry from the pen or "New entry" lands on the Journal page today (FNS-003, approved), and is to show a saved card instead (record `2026-12-06-journal-after-a-save`, decided, not built); that record is about the pen and does not name a workout. After he saves an entry begun from a finished workout, where is he?

- **A.** Back on the workout's summary, with "Saved to your journal. Only you can read it." under the button. Claude's pick.
- **B.** On the Journal page with his entry at the top, as an entry from the pen lands today.
- **C.** On the saved card decided for the pen: the start of what he wrote, and Write another, My journal and Done.

**Why A:** he came from the workout and is not finished looking at it, and the line tells him in words that his entry is saved and private.

**A in full.** He is back where he tapped the button, and one line says the entry is saved. It is built and tested in pull request 392, so it costs nothing more. Later, once the pen has its saved card, an entry from a workout ends differently from one from the pen. Privacy: the summary shows no word of the entry, only that one was saved, and the line goes when he leaves the page. No safety, scoring or licence consequence.

**Pros of A:** He stays with his workout · Tells him the entry is saved and private · Already built.

**Cons of A:** Ends differently from an entry begun with the pen · To read the entry he goes to the journal himself.

**B in full.** He leaves the workout and sees his journal, on the Walk tab, with the entry at the top. It costs a small change to pull request 392: the landing and its tests. Later, when the pen gets its saved card, this landing would be the only one of its kind. Privacy: his other entries are on the screen right after a workout, when other men may be near his phone. No safety, scoring or licence consequence.

**Pros of B:** He sees the entry in its place · The same as the pen today.

**Cons of B:** Takes him away from his workout · Shows his other entries on the screen in the gym.

**C in full.** He sees the card, and "Done" takes him back to the summary. It costs a small slice that is not built: the saved card for the pen comes first, and until then he would land as in A or B. Later, nothing more; every new entry would end the same way. Privacy: the start of what he wrote stays on the screen until he taps. No safety, scoring or licence consequence.

**Pros of C:** Every new entry ends the same way · Lets him write another at once.

**Cons of C:** Waits for a card that is not built · One more tap to get back to the workout.

## Answer

Not answered yet.

## Consequences

What waits on it: the landing after a save in "Write about this workout" (FNS-003, `docs/features/private-journal/requirements.md`). Pull request 392 builds A, and merges as it stands only if the answer is A; with B or C the landing and its tests change first. The button, the entry, its privacy and its question line are decided and do not wait.

This record does not decide what an entry from the pen or from the box under the reading does after a save.

## Source

Pull request 392, the Codex review of 2026-12-30, on the paragraph of FNS-003 that listed this as a thing the record does not say. Board row "Write about this workout" on a finished workout.
