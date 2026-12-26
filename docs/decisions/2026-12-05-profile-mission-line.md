---
kind: decision
decision_id: 2026-12-05-profile-mission-line
title: Who sees the mission line he writes for himself?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-014 (profile)
affects: FNS-014, FNS-002
supersedes: none
atlas_item: c-profile-mission
code: Profile-Q1
option: A
proposed_by: sfcsmithc-afk
answer_number: 285
updated: FNS-014, FNS-002, ADR-0009
---

## Question

In the prototype a man writes a short mission line ("My Mission"), shown on Today, in a morning dialog and on his profile, which every member can read. A man may write something private in it, a prayer or a struggle, which `AGENTS.md` keeps out of group queries. Who sees the mission line?

- **A.** His group always, as in the prototype, with the box saying so before he writes; this needs ADR-0009 changed first.
- **B.** Only he, unless he turns on "Show on my profile". Claude's pick.
- **C.** Only he, always.

**Why B:** what he writes for himself stays his until he chooses to share it, as ADR-0009 makes sharing an explicit act.

**A in full.** His brothers see his line on his profile, and the box where he writes it tells him so first, so the line is a shared field and not a private one. It costs a field in his shared profile and that sentence. Later, a man who writes a prayer or a struggle there anyway has shared it, and making the line private afterwards changes what every man has already shown. Privacy: shared always, with warning; the prototype shares it with no warning. ADR-0009 makes sharing an explicit act he can take back, item by item, so choosing A changes ADR-0009 for this one field: a record that supersedes it is written first, and the contract names it before anything is built. No safety, scoring or licence consequence.

**Pros of A:** Brothers see his line, as in the prototype.

**Cons of A:** A prayer or struggle written there is shared · Needs ADR-0009 changed first.

**B in full.** He sees his line on Today; his brothers see it only if he turns sharing on. It costs the field, one switch and its rules. Later, nothing to undo. Privacy: private until he chooses. No safety, scoring or licence consequence.

**Pros of B:** Private until he chooses to share · Nothing to undo later.

**Cons of B:** A switch and its rules to build.

**C in full.** Only he sees it, on Today. It costs the field. Later, a man who wants to share it cannot. Privacy: never shared. No safety, scoring or licence consequence.

**Pros of C:** Costs the least; never shared.

**Cons of C:** A man who wants to share it cannot.

## Answer

**A.** His group always, as in the prototype, with the box saying so before he writes; this needs ADR-0009 changed first.

Proposed by sfcsmithc-afk in [answer 285](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/285). Accepted by the maintainer on 2026-12-26.

The note sfcsmithc-afk wrote with it, as typed:

```
> Part of accountability is that men can see what they have as their mission and help keep them accountable to it and motivate them.
```

## Consequences

What waits on it: the "Creed" item on the profile screen in the Atlas (the mission line), the line on Today, and that part of the proposed contract FNS-014 (`docs/features/profile/requirements.md`), which marks this BLOCKED. Showing it on Today is a change to FNS-002 made after the answer with prompt P18. It does not approve FNS-014.

## Source

The prototype v254 (`openMotto`, "My Mission" in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; `AGENTS.md`; ADR-0009. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-profile`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 285](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/285), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
