---
kind: decision
decision_id: 2026-12-05-profile-personal-records
title: Which personal records (PRs) does the app keep, and who sees them?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-014 (profile)
affects: FNS-014, FNS-004, FNS-006
supersedes: none
atlas_item: c-profile-prs
code: Profile-Q2
---

## Question

The prototype has two unrelated things called a PR: lifts a man types in for the core lifts, shared with his group and shown on the Board's lift boards; and records worked out when a workout is finished (a heavier weight or more volume than before), worth points and written into a document the group reads. Whether PRs earn points is S4b's (B2). Which PRs does the app keep, and who sees them? What a finished workout marks as a personal record is asked in record `2026-12-06-workout-personal-records` (pull request #132); the two are best answered together.

- **A.** Only PRs worked out from the sets he logged, shown to him on his profile; sharing one with his group is a separate act he chooses. Claude's pick.
- **B.** Only lifts he types in for the core lifts, shared with his group for the lift boards.
- **C.** Both, under two names: worked-out PRs that are his, and typed lifts he shares with the group.

**Why A:** one meaning of PR, taken from what he really lifted, and nothing about his body leaves the phone unless he shares it.

**A in full.** He sees "Back squat, 275 for 5, 12 November" from his own logs. It costs a comparison over the sets FNS-004 stores, a rule for a first-ever lift, and tests. Later, the Board's lift boards need a share action per PR (ADR-0009). Privacy: private until he shares one. Scoring: whether a PR earns points is S4b's; nothing here scores. No safety or licence consequence.

**Pros of A:** One meaning of PR, from what he really lifted · Nothing leaves the phone unless he shares.

**Cons of A:** The lift boards need a share action per PR.

**B in full.** He types his best squat, bench and deadlift; his group sees them on a board. It costs entry fields, a shared document and its rules. Later, the numbers are unchecked, so any score from them would need proof. Privacy: shared by choice when he types. Scoring as A. No safety or licence consequence.

**Pros of B:** Quick to fill the lift boards.

**Cons of B:** Typed numbers are unchecked · Any score from them would need proof.

**C in full.** He sees his own worked-out PRs and, apart, the lifts he chose to share. It costs A and B and the share act. Later, two things to keep apart and explain. Privacy: the clearest, since sharing is explicit. Scoring as A. No safety or licence consequence.

**Pros of C:** The clearest sharing.

**Cons of C:** Costs A and B · Two kinds of PR to explain.

## Answer

Not answered yet.

## Consequences

What waits on it: "Lift PRs" on the profile screen in the Atlas, the per-lift boards on the Board, and the PR part of the proposed contract FNS-014 (`docs/features/profile/requirements.md`), which marks this BLOCKED. FNS-004's summary has no PR count; adding one after the answer is a change to FNS-004 made with prompt P18. It does not decide points (S4b, B2) and does not approve FNS-014.

## Source

The prototype v254 (`drawLifts`, the PR check when a workout is finished, the Board's lift boards in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; review findings R5 and U4; FNS-004. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-profile`.
