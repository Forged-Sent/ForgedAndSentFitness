---
kind: decision
decision_id: 2026-12-06-journal-on-this-day
title: Does his journal bring back what he wrote a year or a month ago today?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003, from the Codex review of pull request 134
affects: FNS-003
supersedes: none
atlas_item: c-journal-otd
code: Journal-Q5
option: A
proposed_by: sfcsmithc-afk
answer_number: 267
updated: FNS-003, P06
---

## Question

The Journal page lists his entries newest first and brings nothing back by itself (FNS-003, approved). In the prototype, when he wrote an entry one year or one month ago today, the Journal page shows "On this day" above the list with its date and its first 180 characters; a tap opens it. An old entry can hold something painful, a confession or a prayer, and the page can be open while someone looks at his screen. Does his journal bring back what he wrote a year or a month ago today?

- **A.** On the Journal page only, a line with the date and a "Read it" button, showing none of his words until he taps. Claude's pick.
- **B.** As the prototype: on the Journal page, the date and the first 180 characters of the entry.
- **C.** Nothing is brought back.

**Why A:** it keeps the reminder of what God has done without putting an old struggle on the screen before he chooses to read it.

**A in full.** He sees "On this day, one year ago, Dec 6, 2025" and "Read it", above the list; never on Today, in a notification or anywhere else, and never a deleted entry. It costs a small slice: a lookup over the entries the page already holds, the line, and tests at month ends and on February 29. Later, a setting to turn it off can be added in Settings if men ask. Privacy: nothing of his words is on the screen until he taps; on the phone only. No safety, scoring or licence consequence.

**Pros of A:** Brings back a memory without showing words until he taps · Small slice.

**Cons of A:** One more tap to read it.

**B in full.** He sees the start of the old entry above the list. It costs A and one more thing: the words would also show in the phone's app switcher, so the preview is hidden when the app goes to the background, where the phone allows it, with a test. Later, the same. Privacy: old words show on the screen when the page opens, to him and to anyone looking. Safety: a hard memory comes back unasked. No scoring or licence consequence.

**Pros of B:** Shows the start of the entry, as the prototype does.

**Cons of B:** Old words appear on screen to anyone looking · A hard memory comes back unasked · Extra work to hide it in the app switcher.

**C in full.** He sees what he sees today. It costs nothing. Later, it can be added. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** No reminder of what God has done.

## Answer

**A.** On the Journal page only, a line with the date and a "Read it" button, showing none of his words until he taps.

Proposed by sfcsmithc-afk in [answer 267](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/267). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "On this day" item of the Journal page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED, and the Atlas item `c-journal-otd`.

This record does not decide search, tags or notifications, and it does not approve the section.

## Source

FNS-003; the prototype v254 (`drawJournalPage` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request 134 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 267](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/267), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
