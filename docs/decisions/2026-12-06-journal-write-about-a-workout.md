---
kind: decision
decision_id: 2026-12-06-journal-write-about-a-workout
title: Does a finished workout offer a way to write about it in his journal?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003, from the Codex review of pull request 134
affects: FNS-003, FNS-004
supersedes: none
atlas_item: c-journal-workout
code: Journal-Q8
option: A
proposed_by: sfcsmithc-afk
answer_number: 229
updated: FNS-003, FNS-004, docs/knowledge/WORK.md
---

## Question

The finished workout locks into a summary with nothing to tap (FNS-004, approved), and a journal entry is begun from under the reading, the pen or "New entry" (FNS-003, approved). In the prototype the finished workout has a button that opens a new journal entry whose first line names the workout's day and title. Does a finished workout offer a way to write about it in his journal?

- **A.** Yes: "Write about this workout" on the summary opens a new private entry whose question line is the workout date and title, and nothing goes back to the workout. Claude's pick.
- **B.** No: he writes about it from the pen or the journal, like any other entry.

**Why A:** the moment after a workout is when a man has something to say about it, and the entry stays as private as any other.

**A in full.** He sees one button on the summary and a new entry with "Workout, Tue, Dec 8: Full Body A" (for example) as its question line. It costs a small slice: the button, the entry's source and question, and tests that the entry is an ordinary private entry and that the workout is unchanged. It adds a button to FNS-004's approved summary, made after the answer with prompt P18. Later, the open record `2026-12-06-workout-lift-notes` (in pull request #132) may put notes on a lift into the journal too; a reflection on a workout is never taken for a note on a lift, and both, as journal entries, follow the journal's export as record `2026-12-06-journal-export` decides. Privacy: the entry is private like any other; only the workout's date and title are copied into it, on the phone, and nothing of the entry reaches the workout, a sent workout or a shared one. No safety, scoring or licence consequence.

**Pros of A:** He can write at the moment he has something to say · The entry is as private as any other · Small slice.

**Cons of A:** Adds a button to FNS-004's approved summary.

**B in full.** He sees the summary as it is. It costs nothing. Later, the button can be added on its own. No privacy, safety, scoring or licence consequence.

**Pros of B:** Costs nothing.

**Cons of B:** One more step to reflect on a workout.

## Answer

**A.** Yes: "Write about this workout" on the summary opens a new private entry whose question line is the workout date and title, and nothing goes back to the workout.

Proposed by sfcsmithc-afk in [answer 229](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/229). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Write about this workout" item of the entry page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED, and the Atlas item `c-journal-workout`.

This record does not decide anything else on the workout summary (FNS-004 and its proposed sections) or lift notes, and it does not approve the section.

## Source

FNS-003 and FNS-004 (the locked summary); the prototype v254 (the journal button in `drawLockedSummary`, `openJournal` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request 134 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 229](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/229), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
