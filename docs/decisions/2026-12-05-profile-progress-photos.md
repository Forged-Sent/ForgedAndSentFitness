---
kind: decision
decision_id: 2026-12-05-profile-progress-photos
title: Where are his progress photos and weigh-ins kept?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-014 (profile)
affects: FNS-014, FNS-005
supersedes: none
atlas_item: c-profile-photos
code: Profile-Q3
---

## Question

The prototype has private progress photos and weigh-ins, compared by date. They are body data: never in a group query (`AGENTS.md`). Q8 keeps journal and body data on the phone for the pilot, with a manual export, and designed so that sync and encryption can come later. The Atlas records the maintainer's answer of 2026-11-30 that the pilot is the full release app as far as functionality. Where are progress photos and weigh-ins kept? Whether Today has a weekly weigh-in, and where his weight is kept, is asked in record `2026-12-06-today-weigh-in`, and a Today box for photos in `2026-12-06-today-progress-photos` (both in pull request #136); the three are best answered together.

- **A.** On the phone only, with the manual export, as Q8 says for body data. Claude's pick.
- **B.** On his account, in storage only he can read, so a new phone has them; this needs Q8 changed for body data.
- **C.** Weigh-ins on the phone, and no photos in the pilot.

**Why A:** it is what Q8 already says for body data, and nothing of his body leaves the phone.

**A in full.** He takes or picks a photo and enters a weight; he compares by date. It costs camera and gallery access, files in the app's own storage, the export and erase, and tests. Later, a lost phone loses them unless exported; sync comes with its own decision and encryption (Q8). Privacy: the strongest; a stolen, unlocked phone is the risk. No scoring or licence consequence. Safety: a weight trend can matter to a man for whom weighing has been unhealthy; the page should not push.

**Pros of A:** Follows Q8 for body data · Nothing of his body leaves the phone.

**Cons of A:** A lost phone loses them unless exported.

**B in full.** He sees them on any phone he signs in on. Q8 keeps body data on the phone for the pilot, so choosing B changes Q8: a record that supersedes it is written first. It costs A, storage rules only he passes, removal with his account (S4a), and the encryption Q8 asks to be ready for. Later, the app holds the most sensitive data it has on a server. Privacy: highest risk if a rule fails. No scoring or licence consequence. Safety as A.

**Pros of B:** Photos follow him to a new phone.

**Cons of B:** Needs Q8 changed · The most sensitive data on a server, high risk if a rule fails.

**C in full.** He enters weights only. It costs a small table and its tests. Later, photos are a step of their own. Privacy as A. No scoring or licence consequence. Safety as A.

**Pros of C:** Small: weights only.

**Cons of C:** No photos in the pilot.

## Answer

Not answered yet.

## Consequences

What waits on it: "Progress photos, private" on the profile screen in the Atlas and that part of the proposed contract FNS-014 (`docs/features/profile/requirements.md`), which marks this BLOCKED. FNS-004 stores nothing about his body and is not changed by this. It does not approve FNS-014.

## Source

Q8 on the Decisions page; `AGENTS.md`; the Atlas decision `atlas-2026-11-30-pilot-scope` in `page-flow.json`; the prototype v254 (`openProgress`, `drawProgress` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-profile`.
