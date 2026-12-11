---
kind: decision
decision_id: 2026-12-10-fns-005-k46-time-checks-before-a-join
title: Whether a second phone's deletion request that joins a deletion under way must pass the time checks first
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the fresh review of the change that fixed FNS-005's K29 to K43, 2026-12-10
affects: FNS-005
supersedes: none
option: A
updated: FNS-005, P19
---

## Question

He asks to delete his account on one phone, and then on a second. Under the maintainer's decision D5 (record `2026-12-09-d5-fns-005-k8-to-k28-fixed-k12-and-k24-accepted`), the second phone's request, with an id of its own, is answered "recorded" as part of the deletion under way, without a recent sign-in, and that phone erases its file (the accepted limit K12). The fixes of K30 and K31 give every id a time and an end, and step 0 now checks that time before it looks for a deletion to join: a second phone whose id is two hours old or more, or more than five minutes ahead, is refused, and keeps its file, closed. That narrows what D5 said of K12 (known problem K46). Which order should step 0 keep?

- **A.** The time checks first, then the join, as the pages say now. A second phone whose id is out of its window is refused: it removes its erase record, erases nothing, and keeps his file closed (the phone's side on that refusal, K56); he can remove the app to remove it. Claude's pick.
- **B.** The join first: any id with no decision joins a deletion under way and is answered "recorded", whatever its time, and that phone erases its file. That includes an id more than five minutes ahead, which D9 otherwise refuses without a decision, and an id whose stored refusal the sweep has removed, while no deletion was under way, which would then be accepted.

**Why A:** every id has one window, with no exception to explain, and the refusal is the safe way to be wrong: the file is kept closed on a phone whose account is being deleted, never erased on a request the server would refuse on its own.

**A in full.** What he sees: on the second phone, if its clock is far off or the request is two hours old or more (K60), "check the phone's date and time" and his file stays, closed; removing the app removes it. Cost: nothing more than the pages say; a test of a join at the boundary. Harder later: nothing. Privacy: a closed file can stay on that phone, as on his other phones (O1).

**B in full.** What he sees: the second phone erases its file whatever its clock says. Cost: step 0's order changed, and its tests. Harder later: step 0 has two orders to explain, and "an id once refused is refused on every later send" gets an exception for a join. Privacy: one fewer closed file left behind.

## Answer

> K46: A, kept as an accepted limit. The time checks come first, and a second phone that is refused tells him to check the phone's date and time and keeps his file closed. M3: A, as the record says. This comment is the decision, recorded as D10.

## Consequences

Choice A, kept as an accepted limit (D10, record `2026-12-10-d10-fns-005-k46-a-accepted-limit-and-m3-a`): step 0 runs the time checks before the join. A second phone whose id holds no decision and is two hours old or more, or more than five minutes ahead, is refused even while a deletion of his account is under way (K64); it tells him to check the phone's date and time, erases nothing and keeps his file closed. FNS-005's requirements (K46 moved from Known problems to Accepted limits, and K12's entry there naming it), its design (step 0 and the phone's step 3) and task 10's join test at the boundary say so, as P19's slice 10 does, in the pull request that answers this record. Slice 10 is the last of S4a's ten. This record does not approve FNS-005.

## Source

Found by the fresh review of the change that fixed K29 to K43, on 2026-12-10, and asked for as an open record by the maintainer's decision D9 of that day; branch `claude/s4a-known-problems` (pull request 168).

Answered in the maintainer's comment of 2026-12-10 on pull request 168, quoted whole above, which he names D10. His merge of that pull request approves this record; it does not approve FNS-005.
