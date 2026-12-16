---
kind: decision
decision_id: 2026-12-11-fns-005-k72-a-second-terms-record-refused
title: What the terms page offers when his account's agreement record is refused for good a second time
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the review of the change that applied the maintainer's decision D14, 2026-12-11 (known problem K72)
affects: FNS-005
supersedes: none
option: A
proposed_by: Chadillac12
answer_number: 184
---

## Question

When the server refuses his account's terms record for good, his file gets a mark that his account must agree again, and the terms page asks him at every start ([FNS-005](../features/sign-in-own-data-sync/design.md), K59; whether sync stays held meanwhile is open record `2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`). If he agrees again and the new record is refused for good too, the mark stays and nothing is sent. What does the page offer him then? Found by the review of D14's change (K72's pick named no way out).

- **A.** "Sign out of this phone", with a line that the server refused the record: he can use the phone signed out, and his file stays, closed. Claude's pick.
- **B.** "Try again" only: he stays on the page until a record is made.
- **C.** Both.

**Why A:** a refusal that repeats will not be settled by trying again, and signing out leaves nothing of his opened or sent.

**A in full.** What he sees: the page, the line and "Sign out of this phone". Cost: a button the page has already (slice 2). Harder later: nothing. Privacy: nothing of his is opened or sent.

**Pros of A:** He can still use the phone, signed out · Nothing of his is opened or sent · The button already exists on the page.

**Cons of A:** He cannot use his account until the refusal is cleared.

**B in full.** What he sees: "Try again" until it works; if the server keeps refusing, the app cannot be used. Cost: little. Harder later: a man shut out of the app. Privacy: as A.

**Pros of B:** Cheap to build · Nothing of his is opened or sent.

**Cons of B:** If the server keeps refusing, he is shut out of the app entirely.

**C in full.** What he sees: both. Cost: A's and B's. Harder later: nothing. Privacy: as A.

**Pros of C:** He can retry or sign out, whichever fits · Nothing of his is opened or sent.

**Cons of C:** Costs both A and B · Retrying rarely helps a refusal that repeats.

## Answer

**A.** "Sign out of this phone", with a line that the server refused the record: he can use the phone signed out, and his file stays, closed.

The maintainer's own answer, [answer 184](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/184), given on 2026-12-12.

## Consequences

Waits on it: what the terms page offers after a second refusal in FNS-005's design, its test on the tasks page, and P19's slice 2. Until it is answered the pages describe A, marked proposed.

This answer stands on K73's choice A (record `2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`, the same day): sync stays held while the mark is there (K93). Applied with S4a's slice 2 on 2026-12-16.

## Source

The review of the change that applied the maintainer's decision D14 (pull request 168), 2026-12-11; known problem K72, whose pick named no way out after a second refusal.

Recorded on 2026-12-12 by the workflow `decision-record.yml` from [answer 184](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/184), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
