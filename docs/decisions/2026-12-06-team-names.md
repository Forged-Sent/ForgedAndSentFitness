---
kind: decision
decision_id: 2026-12-06-team-names
title: How does a team get its name and banner?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed team and owner sections of FNS-006
affects: FNS-006
supersedes: none
atlas_item: c-team-names
---

## Question

In prototype v254 the man who raises a team is its captain; he types its name, up to 32 characters, or picks one of twelve names taken from scripture ("Gideon's 300", "The Watchmen" and ten more), and picks one of ten banners, and the owner can rename a team whose name "isn't fitting". A team's name is shown to his group on the Board. What a team is, who makes one and how a man joins are parked in S4b (B3, B6) and not asked here; this asks only how a team is named. Found writing the proposed team section of FNS-006.

- **A.** The captain types a name or picks one from the list, and a banner; an owner can rename a name that is not fitting. This is what the prototype does.
- **B.** The captain picks a name and a banner from fixed lists only; nothing is typed. Claude's pick.
- **C.** The captain types a name, and the group sees it only after an owner has approved it.

**Why B:** a name nobody types cannot carry anything offensive or private, so no one has to watch names or rename a team.

**A in full.** He types his team's name or taps one of the twelve, and picks a banner; his group sees it at once. It costs a name field with limits, a check on the server that it is not empty or too long, the lists, a way for an owner to rename it, and tests. Later, every team name is text a man typed that the whole group sees, so it needs the same report and review as a Rally post (record `2026-12-05-rally-moderation`). Privacy: a man can put something about himself or another man in a name. No safety, scoring or licence consequence: the twelve names cite scripture references, not quoted text.

**B in full.** He taps one of the names and one of the banners; two teams in one group cannot take the same name. It costs the two lists, a check on the server that the name is one of them and free in the group, and tests. Later, the list may run short in a large group, and a new name is a change to the list in a pull request. No privacy, safety, scoring or licence consequence.

**C in full.** He types a name and sees "Waiting for approval" until an owner approves it; his group sees the team with no name, or a placeholder, until then. It costs A, plus a waiting state, an owner action to approve or refuse, and what the team is called meanwhile. Later, a team cannot be shown by name until an owner acts, so an owner has to be at hand at the start of every campaign. Privacy: nothing typed is shown before an owner has read it. No safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Raise a team" item on the Campaign and team screen in the Atlas, and the naming part of the proposed team section of FNS-006 (`docs/features/groups-teams-board/requirements.md`). What a team is (B3), team totals (B4) and joining (B6) stay parked in S4b and are not decided here.

This record does not approve FNS-006 or any part of it.

## Source

The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): `openRaiseTeam`, `CAMP_NAMES` and `CAMP_BANNERS`, described here and not decided. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-team-and-owner`.
