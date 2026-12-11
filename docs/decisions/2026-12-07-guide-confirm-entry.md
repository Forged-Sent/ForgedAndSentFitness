---
kind: decision
decision_id: 2026-12-07-guide-confirm-entry
title: How does he check what the guide understood before a meal or set is saved?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-004, FNS-011
supersedes: none
---

## Question

When one sentence describes several foods or sets, should he review them together, in the usual form, or one at a time? The proposal would be editable and only his deliberate tap would write it through the ordinary entry path. A valid model response can still identify the wrong movement, amount or unit. [S066] [S086] [S087] [S095]

- **A.** Show one editable card with every affected row and a single Save. Claude's pick.
- **B.** Fill an unsaved copy of the usual food or workout form and let him tap Apply.
- **C.** Let him review and save each proposed row separately.
- **D.** Let him choose rows from one preview and save the selected rows together.

**Why A:** He can check a whole set list at a glance, fix the one load he meant to change and save once during a rest.

**A in full.** Show the resolved movement or food, units, servings or reps, and the change to each row. A clear draft takes one Save after dictation or typing. Ask a focused question for a missing amount or uncertain target. Build a batch write with a stable client event ID, readable labels, and a way to cancel. A long meal needs careful layout so a hidden row never slips through. [S066] [S086] [S094] [S096]

**B in full.** He reviews familiar fields and taps Apply once. This reuses the familiar layout but requires a separate unsaved draft. The existing workout field handlers can write as he types. Connecting model guesses to those handlers too early would change his log while he was still checking it. Moving among several foods or sets could take longer. [S086]

**C in full.** Each food or set gets its own Save or Skip. A mistaken last item cannot hold up the first, but his meal or workout may be partially recorded if he leaves mid-review. Build per-row event IDs and show unmistakably which rows were already saved after a retry. He must act on every row, which adds effort between sets. [S083] [S086]

**D in full.** He sees all proposed rows, selects the ones he wants, then taps Save. Build selection and screen-reader feedback and save the selected group consistently on retry. A man can leave out an uncertain food without re-entering the others. It adds a selection step and risks overlooking an unselected row. Keep a missing unit visible until fixed or its row is dropped. [S083] [S086] [S096]

## Answer

Not answered yet.

## Consequences

Assisted entries for the requested first release wait on this answer. In each option, verify owner, unit, editable target and draft revision at Save. The comparison assumes an unconfirmed card can survive a pause but is lost if the process dies. Tell him what to repeat when he returns. Already confirmed rows remain durable. A repeated tap or network retry must not duplicate an entry. A finish request would open the ordinary Finish flow. Sharing would need a released sharing action and its own confirmation. Saving a meal grants no permission to disclose it, changes no scoring rule and supplies no authority to retain vendor data beyond its terms. The manual entry screen stays available. [S003] [S012] [S083] [S086] [S103]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#what-one-tap-would-authorize) · [T4 · interpreting a proposed action](../research/2026-12-ai-guide-and-fuel/trade-studies/T4-model-location.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
