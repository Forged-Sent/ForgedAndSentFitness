---
kind: decision
decision_id: 2026-12-05-challenges-withdraw
title: May a man take back a challenge attempt he has sent?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-013 (weekly challenges)
affects: FNS-013, FNS-006
supersedes: none
atlas_item: c-challenges-withdraw
code: Challenges-Q7
---

## Question

In the prototype a man can remove a submission while the week is open, and keeps up to ten attempts per challenge, the best one counting. Under the proposed contract FNS-013 an attempt is accepted by the server and scores come only from the server (ADR-0007). May he take back an attempt he has sent?

- **A.** No: an accepted attempt stays; he can send a better one before the close, and the best counts. Claude's pick.
- **B.** Yes, while the week is open; the standings and his score are worked out again without it.
- **C.** Only his last attempt, and only within ten minutes of sending it, to undo a mistake.

**Why A:** a sent result is a fact the server has scored from; a better attempt replaces it in the standings without anything being taken back.

**A in full.** He sees his attempts and the best one marked. It costs nothing more than attempts. Later, a mistyped result stays in his list, and a mistyped result higher than his real one stays his best, with nobody able to correct it. Privacy: his results and their proof stay visible to his group as long as the keeping records allow. No safety or licence consequence. Scoring: facts are never removed, which suits the ledger of ADR-0007.

**Pros of A:** Costs nothing more · A scored result is never taken back; a better attempt replaces it.

**Cons of A:** A mistyped higher result stays his best.

**B in full.** He sees a Remove button until the close. It costs a withdrawal the server accepts, standings and scores worked out again, and tests. Later, standings can move backwards during the week. Privacy: a withdrawn result and its proof leave the group's view. No safety or licence consequence. Scoring: a fact can be withdrawn, which the ledger has to allow.

**Pros of B:** He can remove a mistake all week.

**Cons of B:** Standings can move backward during the week · The ledger must allow withdrawn facts.

**C in full.** He sees "Undo" for a short time after sending. It costs B with a timer. Later, the same as B within its window; a mistake noticed later stays. Privacy: as B within the window, as A after it. No safety or licence consequence.

**Pros of C:** Undoes a quick mistake.

**Cons of C:** Costs B plus a timer · A mistake noticed later stays.

## Answer

Not answered yet.

## Consequences

What waits on it: deleting an attempt in the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. It does not decide scoring (S4b) and does not approve FNS-013.

## Source

The prototype v254 (Remove and Re-attempt on the challenge page, `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; ADR-0007. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.
