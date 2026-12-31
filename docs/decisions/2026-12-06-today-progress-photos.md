---
kind: decision
decision_id: 2026-12-06-today-progress-photos
title: Does Today have a weekly progress-photos box?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002
affects: FNS-002, FNS-004, FNS-005
supersedes: none
atlas_item: c-today-photos
code: Today-Q6
option: B
proposed_by: sfcsmithc-afk
answer_number: 240
---

## Question

The app stores nothing about his body (FNS-004, approved), and body data is kept on the phone for the pilot (Q8). In the prototype, on his Sabbath, Today shows a Photos box that checks when he has added his progress photos (front, side and back) for the day; the photos are taken on his Profile page and uploaded, and the prototype shows them in his own profile. Who else could read them on its server was not checked. The Profile is a contract of its own, written separately, and whether progress photos exist at all is its question. Photos of a man's body are the most sensitive pictures the app could hold. Does Today have a weekly progress-photos box?

- **A.** No photos card or box in the first release; progress photos, if any, are a question for the Profile contract. Claude's pick.
- **B.** On his Sabbath a photos card, not one of the boxes, that reminds him and shows done once he has taken his photos for the day, with the photos kept on his phone only, as Q8 has it for the pilot.

**Why A:** the box only reminds him of photos that do not exist in the app yet, and it should not be built before the place that keeps them.

**A in full.** He sees no Photos box. It costs nothing. Later, once the Profile contract decides whether progress photos exist and where, the box can be added with them. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · Nothing is built before the place that keeps photos.

**Cons of A:** No photo reminder in the first release.

**B in full.** He sees, on the weekly rest day of his stored plan (on Sunday if he has no stored plan), a photos card above Today's boxes that shows done once the day's photos are taken, read from where the Profile contract keeps them on the phone; it never counts toward his ring or a full day. It costs a small slice on Today, with a test that the card is right after a restart, and it waits for the Profile contract to answer whether photos exist and to keep them on the phone. It amends FNS-004's rule that the app stores nothing about his body, after the answer with prompt P18. Later, any change to where photos are kept is a change to Q8. Privacy: the photos, their file names, when they were taken and the card's state are never sent to the project: not with his days (FNS-005), not in a group read, a log line or a score. Where the photos live, and whether the phone's own backup copies them, is the Profile contract's to say. Safety: a weekly look at his body, with no comparison and no advice. No scoring or licence consequence.

**Pros of B:** A Sabbath reminder that does not count toward the ring.

**Cons of B:** Waits on the Profile contract · Amends FNS-004's rule that nothing about his body is stored.

## Answer

**B.** On his Sabbath a photos card, not one of the boxes, that reminds him and shows done once he has taken his photos for the day, with the photos kept on his phone only, as Q8 has it for the pilot.

Proposed by sfcsmithc-afk in [answer 240](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/240). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Sabbath-only photos box" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED, and the Atlas item `c-today-photos`.

This record does not decide whether progress photos exist or where they are kept (the Profile contract), the weigh-in (record `2026-12-06-today-weigh-in`), or points, and it does not approve the section.

## Source

Q8 on the Decisions page; FNS-004 ("Nothing about the body"); `seed/tasks.json`; the prototype v254 (the photos box in `derive`, `openProgress`, `addProgPhoto` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 240](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/240), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
