---
kind: decision
decision_id: 2026-12-06-team-names
title: How does a team get its name and banner?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed team and owner sections of FNS-006
affects: FNS-006
supersedes: none
atlas_item: c-team-names
code: S4b-Q2
option: B
proposed_by: sfcsmithc-afk
answer_number: 234
---

## Question

In prototype v254 the man who raises a team is its captain; he types its name, up to 32 characters, or picks one of twelve names taken from scripture ("Gideon's 300", "The Watchmen" and ten more), and picks one of ten banners, and the owner can rename a team whose name "isn't fitting". A team's name is shown to his group on the Board. What a team is, who makes one, who may name it and how a man joins are parked in S4b (B3, B6), and what an owner may do is parked too (B5); none is asked here. This asks only how a name and a banner are chosen, whoever chooses them. Found writing the proposed team section of FNS-006.

- **A.** A name is typed, up to 32 characters, or picked from the list, and a banner is picked from its list; a name that is not fitting can be changed afterwards. This is what the prototype does.
- **B.** A name and a banner are picked from fixed lists only; nothing is typed. Claude's pick.
- **C.** A name is typed and a banner picked from its list; the banner shows at once, and the name only once it has been approved.

**Why B:** a name nobody types cannot carry anything offensive or private, so no one has to watch names or rename a team.

**A in full.** The name is typed or tapped from the twelve, a banner is picked, and his group sees both at once; who may change a name that is not fitting, and who names a team at all, wait on B3 and B5. It costs a name field with limits, a check on the server that it is not empty or too long, the lists, a way to change a name, and tests. Later, every team name is text a man typed that the whole group sees, so it needs the same report and review as a Rally post (record `2026-12-05-rally-moderation`). Privacy: a man can put something about himself or another man in a name. No safety, scoring or licence consequence: the twelve names cite scripture references, not quoted text.

**Pros of A:** Teams can have names of their own.

**Cons of A:** Every typed name needs report and review, like a Rally post · A man could put something private or unfitting in a name.

**B in full.** One of the names and one of the banners are tapped. It costs the two lists, a check on the server that the name is one of them, and tests. Later, whether two teams may share a name, and when a name is free again, go with what a team is (B3); a new name is a change to the list in a pull request. No privacy, safety, scoring or licence consequence.

**Pros of B:** Nothing typed, so nothing offensive or private · No one has to watch or rename teams.

**Cons of B:** Names are limited to the list.

**C in full.** The name is typed and the banner picked; his group sees the banner and "Waiting for a name" until the name is approved. Who approves waits on B5. It costs A, plus a waiting state, an action to approve or refuse, and what the team is called meanwhile. Later, a team cannot be shown by name until someone approves it, so someone has to be at hand at the start of every campaign. Privacy: nothing typed is shown before it has been read. No safety, scoring or licence consequence.

**Pros of C:** Nothing typed is shown before someone reads it.

**Cons of C:** Costs A plus an approval step · Someone must approve names at the start of every campaign.

## Answer

**B.** A name and a banner are picked from fixed lists only; nothing is typed.

Proposed by sfcsmithc-afk in [answer 234](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/234). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Raise a team" item on the Campaign and team screen in the Atlas, and the naming part of the proposed team section of FNS-006 (`docs/features/groups-teams-board/requirements.md`). What a team is (B3), team totals (B4) and joining (B6) stay parked in S4b and are not decided here.

This record does not approve FNS-006 or any part of it.

## Source

The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): `openRaiseTeam`, `CAMP_NAMES` and `CAMP_BANNERS`, described here and not decided. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-team-and-owner`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 234](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/234), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
