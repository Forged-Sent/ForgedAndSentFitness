---
kind: decision
decision_id: 2026-12-30-swap-equipment-source
title: Which equipment should the swap list use after a workout starts?
status: open
decided_on:
decided_by: maintainer
recorded_from: pull request 209 review of the workout swap list
affects: FNS-004, FNS-005
supersedes: none
atlas_item: swap-equipment-source
---

## Question

A started workout keeps its own exercises. The swap list also needs names and weight rules for exercises outside that copy. The approved swap decision does not say which equipment to use if the plan changes or cannot be read.

- **A.** Keep the equipment that applied when the workout started. Claude's pick.
- **B.** Use the current plan whenever he opens the list.

**Why A:** A plan change on another phone should leave today's workout consistent, including a lift he puts back.

**A in full.** He sees names and weight rules for the equipment he started with, even if the plan is unavailable. This requires a session snapshot, a database upgrade and a rule for older sessions without that snapshot. Future sync changes must account for the extra field. It would store one more equipment setting alongside his workout. He may still need to choose a different lift if his equipment changes. Scoring and licences stay the same.

**Pros of A:** Stable names and weights · Works without the plan.

**Cons of A:** Storage and migration work · Older sessions lack the setting.

**B in full.** He sees names and weight rules from his current plan. If the plan cannot be read, the list is unavailable and logging stays open. This has the lower build cost because the list can read the plan already on the phone. A later change to equipment could give a restored lift a different name or weight requirement and make history harder to interpret. It adds no personal data, scoring or licence changes.

**Pros of B:** No new field · Reflects equipment changes immediately.

**Cons of B:** Needs a readable plan · Restoring a lift can change its weight rule.

## Answer

Not answered yet.

## Consequences

The equipment rule for swaps when the plan differs from the session, the handling of an unavailable plan and any new snapshot field wait on this answer. It does not change existing workout entries, completion credit, or the reasons allowed by `2026-12-06-workout-swaps`. The Atlas item is `swap-equipment-source`.

## Source

Pull request #209, review of the equipment exception in the workout logging contract.
