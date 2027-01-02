---
kind: decision
decision_id: 2026-12-06-journal-after-a-save
title: After he saves a new entry from the pen, what does he see?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003, from the Codex review of pull request 134
affects: FNS-003
supersedes: none
atlas_item: c-journal-saved
code: Journal-Q2
option: A
proposed_by: sfcsmithc-afk
answer_number: 264
updated: FNS-003, P06
---

## Question

As FNS-003 was approved, a new entry saved from the pen or from "New entry" takes him to the Journal page, where it stands at the top; the box under the reading keeps its own line, "Saved to your journal. Only you can read it." and a "My journal" button. In the prototype a save from the pen shows a card instead: "Saved to your journal." with the start of what he wrote, "Only you can read it.", and "Write another", "My journal" and "Done", with a line about Praying for when the entry is a prayer. After he saves a new entry from the pen, what does he see?

- **A.** A saved card on the entry page: the start of what he wrote, that only he can read it, and Write another, My journal and Done. Claude's pick.
- **B.** The Journal page with his entry at the top, as FNS-003 was approved.

**Why A:** it tells him in words that the entry is saved and private, and lets him write another or go back to what he was doing, which matters when the pen is on every page.

**A in full.** He sees the card after a save from the pen or from "New entry"; "Done" takes him back to the page he came from. When the entry is a prayer that is not yet answered, under record `2026-12-06-journal-tags-and-prayers`, one more line says it waits under Praying for, and nothing is said for an answered one. It costs a small slice: the card, its three buttons, and widget tests, including Back and a screen reader. It changes an approved step of FNS-003 (the landing after a save), made after the answer with prompt P18. Later, nothing more. No privacy, safety, scoring or licence consequence; the card shows only his own words on his own phone.

**Pros of A:** Tells him in words that it is saved and private · Lets him go back to what he was doing.

**Cons of A:** Small slice · Changes an approved step of FNS-003.

**B in full.** He sees what he sees today. It costs nothing. Later, once the pen is on every page (FNS-010, proposed), a save from another tab leaves him on the Journal page of the Walk tab or of Today, away from where he was. No privacy, safety, scoring or licence consequence.

**Pros of B:** Costs nothing; as approved.

**Cons of B:** Once the pen is on every page, a save takes him away from where he was.

## Answer

**A.** A saved card on the entry page: the start of what he wrote, that only he can read it, and Write another, My journal and Done.

Proposed by sfcsmithc-afk in [answer 264](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/264). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Saved card with its shortcuts" item of the Journal page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED, and the Atlas item `c-journal-saved`.

This record does not decide the box under the reading (approved), tags or prayers (record `2026-12-06-journal-tags-and-prayers`), or the pen on other tabs (FNS-010), and it does not approve the section.

## Source

FNS-003 (`design.md`, differences from the prototype: "After saving an entry from the pen he lands on the Journal page"); the prototype v254 (`openJournal` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request 134 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 264](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/264), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
