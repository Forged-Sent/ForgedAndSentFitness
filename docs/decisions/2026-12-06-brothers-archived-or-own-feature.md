---
kind: decision
decision_id: 2026-12-06-brothers-archived-or-own-feature
title: Is Brothers part of the archived mentoring, or a feature of its own?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, from the Atlas items brothers and c-brothers
affects: FNS-003, FNS-006
supersedes: none
atlas_item: c-brothers
code: Journal-Q1
---

## Question

In prototype v254 the Walk tab has three buttons: Brothers, Journal and Prayers. Brothers opens only the Paul and Timothy mentoring page ("your Paul, your Timothys and your weekly check-in"), and that mentoring is archived (the maintainer's answer D3a of 2026-11-30, in the Atlas's decisions). The journal lives on Walk without the Brothers and Prayers parts until they exist (his decision of 2026-11-17, in FNS-003), and Prayers is a planned screen with no approved scope, listed in the Atlas as waiting on S4b (FNS-006, itself a proposed stub). The Atlas lists Brothers twice: as the planned screen Brothers and inside the archived mentoring. Is Brothers part of the archived mentoring, or a feature of its own? Found by the overnight run of 2026-12-05.

- **A.** Brothers is archived with the mentoring: the Walk tab has no Brothers button and shows his journal, with Prayers beside it only if Prayers is approved and built. Claude's pick.
- **B.** Brothers is a pilot feature of its own: a page on the Walk tab that lists the men of his group, each opening what a brother may see of him, with no pairing, no check-in and no points. It waits on the groups of S4b and on what a profile shows to a brother, which no contract decides yet.
- **C.** Not now: the Walk tab stays as it is, and this is asked again with the contract for groups (S4b).

**Why A:** in v254 the Brothers button opens nothing but the Paul and Timothy page, so once that page is archived there is nothing behind the button.

**A in full.** He sees his journal on the Walk tab, as he does today, and no Brothers button; a Prayers button appears beside it only if Prayers is approved and built, which this record does not decide. It costs nothing to build: the Atlas drops the planned screen Brothers, and FNS-003's "until they exist" no longer waits on a Brothers part. Later, if mentoring comes back (D3a archives it "or for later"), Brothers comes back with it, in the contract that brings it. No privacy, safety, scoring or licence consequence: nothing about another man is shown.

**Pros of A:** Nothing to build · Nothing sits behind an empty button.

**Cons of A:** Brothers comes back only if mentoring does.

**B in full.** He taps Brothers on the Walk tab and sees the men of his group, and each opens the part of that man's profile a brother may see. In v254 nothing like this exists outside the mentoring page, so it is new, written from the contracts and not from the prototype. It costs a contract of its own, a screen, and a list of his group's members that the server allows him to read: it waits on S4b's groups and their rules on the server (FNS-006), and on what a brother may see of a profile, which no contract on `main` says yet (the Atlas item `c-profile`). Later, it is one more place that shows who is in his group, beside the team and the board, and it has to agree with them when a man leaves. Privacy: it may show nothing private (prayers, the journal, nutrition, injuries, body measurements), and who may read the list is checked on the server. Scoring: none; the prototype's points for recruiting brothers are not part of it. No safety or licence consequence.

**Pros of B:** A page of his group's men.

**Cons of B:** Brand-new feature, not in the prototype · Needs its own contract and waits on S4b's groups.

**C in full.** He sees his journal on the Walk tab, as today. Nothing is built for Brothers, and the Atlas keeps it as a planned screen until the S4b contract asks this again with groups in view. It costs nothing now. Later, the question returns, and the Atlas carries a planned screen that may be dropped. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing now; asked with groups in view.

**Cons of C:** The question comes back · The Atlas carries a screen that may be dropped.

## Answer

Not answered yet.

## Consequences

What waits on it: the planned screen Brothers in the Atlas and its decision item `c-brothers`, the buttons on the Walk tab, and FNS-003's line that the journal lives on Walk without the Brothers part until it exists. No contract for Brothers is written until this is answered.

This record does not decide anything about the Paul and Timothy mentoring, which stays archived (D3a), about Prayers (S4b, FNS-006), or about the journal itself (FNS-003). It approves no contract.

## Source

The Atlas items `brothers` (the planned screen) and `c-brothers`, whose detail on `main` read "It is in v254 and in no contract. What it shows and who can see it is not written.", and the archived item `mentoring`, in `docs/architecture/explorer/page-flow.json`. The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit pinned in the Atlas): the Walk tab's buttons (`walk-seg`, where Brothers is `data-w="mentor"`), `paintWalkSeg`, and the help line "Brothers: your Paul, your Timothys and your weekly check-in", described here and not decided. That Brothers opens only the mentoring page was found by the overnight run of 2026-12-05. FNS-003's requirements (`docs/features/private-journal/requirements.md`, ways in). Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/brothers-question`.
