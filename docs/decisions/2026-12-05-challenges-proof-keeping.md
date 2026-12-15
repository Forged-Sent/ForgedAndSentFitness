---
kind: decision
decision_id: 2026-12-05-challenges-proof-keeping
title: How long is a challenge proof video kept?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-013 (weekly challenges)
affects: FNS-013, FNS-005
supersedes: none
atlas_item: c-challenges-keeping
code: Challenges-Q5
---

## Question

The prototype's Terms say "Rally and challenge-proof photos and videos are deleted after 30 days", and nothing in it does so (finding I4). A proof video can show a man's body, home and family. This matters only if proof is kept at all (record `2026-12-05-challenges-proof`). How long is a proof video kept?

- **A.** Until 30 days after the week it was sent for has closed; the result stays. Claude's pick.
- **B.** Until the season ends, so the standings of a season can be checked to the end.
- **C.** Until he deletes it or deletes his account.

**Why A:** long enough for anyone to look into a doubtful result that week, and no longer.

**A in full.** He sees his proof for about a month after the week, then the result without it. It costs a storage lifecycle rule and a placeholder for an expired video. Later, a doubtful result older than that cannot be looked into. Privacy: videos do not stay. No safety, scoring or licence consequence.

**Pros of A:** Long enough to check a doubtful result · Videos do not stay.

**Cons of A:** Older doubtful results cannot be looked into.

**B in full.** He sees his proof until the season closes. It costs a lifecycle rule tied to the season's end, which S4b's board period (B18) defines. Later, more video kept longer. Privacy: up to a season of his videos are stored. No safety, scoring or licence consequence.

**Pros of B:** A whole season's standings can be checked.

**Cons of B:** Up to a season of his videos are stored.

**C in full.** He sees every proof he ever sent. It costs deletion by him and with his account. Later, the most stored, longest. Privacy: kept until he acts. No safety, scoring or licence consequence.

**Pros of C:** He keeps every proof he sent.

**Cons of C:** Stores the most, the longest.

## Answer

Not answered yet.

## Consequences

What waits on it: the storage lifecycle for proof in the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. Rally's media has its own record (`2026-12-05-rally-keeping`, proposed with the Rally contract); the two may be answered alike. It does not approve FNS-013.

## Source

The prototype v254 (Terms item 9, `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; review finding I4. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.
