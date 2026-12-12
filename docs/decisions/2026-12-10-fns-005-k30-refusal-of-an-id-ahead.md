---
kind: decision
decision_id: 2026-12-10-fns-005-k30-refusal-of-an-id-ahead
title: How long the server keeps its refusal of a deletion request id whose time is ahead of the server's
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the fresh review of the change that fixed FNS-005's K29 to K43, 2026-12-10
affects: FNS-005
supersedes: none
option: A
---

## Question

Under the maintainer's decision D8 of 2026-12-10 (record `2026-12-10-d8-fns-005-k29-to-k43-fixed-k32-departure-kept`), K30 of [FNS-005](../features/sign-in-own-data-sync/requirements.md) is fixed as its pick says: a deletion request id is a lowercase UUID of version 7 that carries the time the phone made it, and the server refuses an id whose time is more than five minutes after its own. K30's pick also said that such a refusal is "kept for no longer than two hours after the server's time". That part cannot hold together with the rest of the contract: once that refusal is deleted, the same id, whose time has since come into the window, has no decision and could be accepted, so one id would get two answers. Applying the pick, the change kept the refusal until two hours after the time the id carries instead; its fresh review found that this lets a faulty or altered phone of his leave any number of refusals that are kept for as long as the times it chose (this is known problem K45). Which way should the server go?

- **A.** An id more than five minutes ahead is refused **without a decision document**: nothing is stored for it. The phone that sent it removes its erase record on that definite refusal, and he asks again with a new id once his clock is right, so an honest phone never sends that id again. If that answer is lost, an honest phone sends the same id again (step 4 of its side), and once the id's time is in range it is decided then, which is the deletion he confirmed on that phone; a faulty or altered phone could do the same (K54). Claude's pick.
- **B.** As the change has it: the refusal is a decision document kept until two hours after the time the id carries, however far ahead, so the id is never accepted later; a faulty or altered phone can leave refusals that are kept a long time.
- **C.** As B, but the server also refuses, without storing anything, an id more than one day ahead, so no refusal is kept longer than a day and two hours.
- **D.** As the pick said: the refusal is kept for two hours after it was given; an id that comes into range later may then be decided again.

**Why A:** it stores nothing that a phone's chosen time can keep, it changes nothing for an honest phone that receives the clock-ahead refusal, and the one id that can get two answers (a clock-ahead refusal, then a decision once in range, K54) is about his own account, which he asked to delete on that phone.

**A in full.** He sees the same as today: his phone's clock is ahead, he is told to check its date and time and ask again, and his file is untouched. To build: the Function answers that refusal before its transaction, writes nothing, and a test sends the id again in range. Makes harder later: nothing. No privacy, scoring or licence consequence.

**B in full.** He sees the same. To build: as the pages say now. Makes harder later: the sweep's documents are not bounded in time by the server. No privacy consequence; a storage cost on his own path only.

**C in full.** He sees the same; a phone more than a day ahead gets the same refusal. To build: one more check in step 0 and its test. Makes harder later: nothing. No privacy consequence.

**D in full.** He sees the same. To build: the sweep deletes by the time given. Makes harder later: the rule "one id, one decision" has an exception to state. No privacy consequence.

## Answer

> K45: A, refuse an id more than five minutes ahead without storing a decision. K46 and M3: write each as an open record in this pull request. This comment is the decision, recorded as D9.

## Consequences

Choice A: an id more than five minutes ahead of the server's time is refused, with the reason that the phone's clock is ahead, and no decision is stored for it. FNS-005's design (step 0 and how long a decision is kept), its tests on the tasks page and P19's slice 10 tests say so, in the pull request that answers this record. Nothing else of S4a waits on it.

After the answer, the "A in full" paragraph above was changed (commit `251aabcf`, 2026-12-10 at 15:51; the answer came at 15:11): its build step became "in step 0, after the decision held for the id is looked up (an id more than five minutes ahead never has one), the Function answers that refusal and writes nothing; a test sends the id again in range, and it is decided then as a new id", and it gained "If the answer is lost, an honest phone sends the same id again and can have it decided then, which is the deletion he confirmed on that phone." It is put back above to the text that was answered; that correction now lives in K54's row of FNS-005's [requirements](../features/sign-in-own-data-sync/requirements.md), which names the change to step 0 of FNS-005's design, and in D13's record (`2026-12-10-d13-fns-005-k44-to-k67-fixed-as-their-picks-say`), under which choice A's line and its reason above were also reworded.

## Source

Found by the fresh review of the change that fixed K29 to K43, on 2026-12-10, branch `claude/s4a-known-problems` (pull request 168).

Answered in the maintainer's comment of 2026-12-10 on pull request 168, quoted whole above, which he names D9 (record `2026-12-10-d9-fns-005-k45-a-and-open-records-for-k46-and-m3`). His merge of that pull request approves this record; it does not approve FNS-005.
