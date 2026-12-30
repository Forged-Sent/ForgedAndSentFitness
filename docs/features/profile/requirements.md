---
kind: feature-spec
feature_id: FNS-014
status: proposed
risk: high
owner: maintainer
source_ref: claude/contract-profile
source_sha: 4f26f6e301be26dc37a7162fbe8d34181a47e719
approved_by: none
test_plan: rules tests in the emulator that another member reads only the fields the visibility record allows and never a private field; a man of another group and a signed-out client read nothing; PRs as the PR record decides (worked out from stored sets with close and reopen on a real SQLite file, or typed lifts with entry tests and the sharing it chooses); unsharing a field and leaving the group remove what others read, in rules tests; a rules test that the man cannot write his shared projection himself; a rules test that two men who share a second group, after one leaves the first, cannot read each other through the first group's path; progress photos and weigh-ins kept as their record says and removed with his data; the mission line shown to every member of his group and to no one outside it, as its record decided; widget tests for his own profile and another man's; text scale 1.3 and 390 by 844 golden images in dark and light
verified_tests: none
implementation_paths: none
verification: none
---

# Profile

**Proposed, not approved, and not built.** Drafted by Claude in the overnight run of 2026-12-05 with prompt P08's method, as the maintainer's decision D4 of that day asks: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-profile`: his own profile, another man's profile in his group, and the profile section of Settings. Another man's profile waits on S4b (FNS-006): there is no group before it.

## What is already decided

- **Q2** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): a man's total, never a per-category breakdown, is shown to others; faith points are never shown per man; a man sees his own; he can hide himself from the individual ranking.
- **Q5**: point values are hidden until server scoring exists. **Q6**: the streak counts days with the devotional done.
- **Q8**: journal and body data are kept on the phone for the pilot, with a manual export, designed so that sync and encryption can come later without a rework.
- **`AGENTS.md`**: private prayers, reflections, nutrition, injuries and body measurements never appear in group queries; scores are server-authoritative.
- **ADR-0009**: sharing is an explicit, revocable act per item; faith participation is shared only as boolean facts, and Q2 narrows that further.
- **FNS-004** (approved): the app stores and asks for nothing about his body; workout summaries have no PR count yet.
- **Parked in S4b, not asked here:** B2 (points, including any for PRs), B5 (what an owner sees), B6 (joining and invitations), B11 (hiding his total), B12 and B13 (faith points), B17 (whether members see a picture or a name only).

## Approved user outcome and scope

None yet. Proposed: his own profile shows him his lifts, his streak and his mission; another man's profile shows what that man chose to share and nothing private.

Proposed acceptance:

1. **His own profile** shows his display name, his streak (Q6), his week, and what the records below decide. Point values follow Q5.
2. **Personal records.** Which records are his PRs, and who sees them, is **BLOCKED** on record `2026-12-05-profile-personal-records`.
3. **Another man's profile.** What a brother sees is **BLOCKED** on record `2026-12-05-profile-what-others-see`. Whatever is chosen, it never shows a private field (the list in `AGENTS.md`), a per-category breakdown, or anything from which his faith participation per day can be read (Q2, ADR-0009).
4. **Progress photos and weigh-ins.** Whether they are in the pilot and where they are kept is **BLOCKED** on record `2026-12-05-profile-progress-photos`. They are never seen by anyone but him.
5. **The mission line.** Decided by [`2026-12-05-profile-mission-line`](../../decisions/2026-12-05-profile-mission-line.md) (A, 2026-12-26): his group always sees it, as in the prototype, and the box where he writes it tells him so before he writes. It is a shared field, not a private one, and is part of his shared profile; it is the one field shared without a per-item choice, an exception to ADR-0009 that the ADR now records. It is also shown on Today (FNS-002). A man of another group never sees it.
6. **Invite** belongs to joining a group (S4b, B6); this contract draws no invite of its own.
7. **Out of scope:** Paul and Timothy (archived, D3a of 2026-11-30); the Bold Step (Q1); points for recruiting.

## Authorization, privacy and data ownership

| Actor | Resource | Read | Write |
|---|---|---|---|
| The man | His own profile fields, on the phone and on his account, and what he chooses to share | Yes | His own fields and his sharing choices |
| The man | His shared profile (the server's projection that others read) | Yes | **No**: only the server writes it |
| A member of his group | His shared profile in that group | Only the fields the visibility record allows (**BLOCKED** on record `2026-12-05-profile-what-others-see`), and only while both are members of the group named in the document's path | No |
| A man of another group, or a signed-out client | Any profile | **No** | No |
| The server | The shared projection, with the totals and streaks others see | Yes | Only the server |

- Anything another man sees is a server projection of what may be shared, never his private records read from the phone of another man.
- Progress photos and weigh-ins are body data: never in a group read, a log, a report or a notification.
- Deleting his data removes his photos, weigh-ins and shared profile.
- **Proposed: sharing can be taken back.** When he stops sharing a field, the server removes it from what others read, and the next read of his profile no longer has it. A man who leaves the group, or is removed from it, can no longer read its members' profiles, and his own leaves theirs. Every read of another man's profile checks, on the server, that the reader and the man are both members, at that moment, of the group named in the path of the document read; a membership they share in another group does not count. Whether a man may be in more than one group is parked in S4b (B6).

## Failure, offline and migration behavior

- His own profile works offline from what is on the phone. Another man's needs the network and says so when it cannot load; as proposed, it is not kept on the phone for reading offline, so a field he stops sharing, or a man who leaves, is not shown from an old copy.
- A photo or weigh-in, if kept, is saved before it is shown as saved; a failed save says so.
- Undecided items are named above, each with its open record.

## Evidence and traceability

- The Atlas: screen `profile` and its items, Settings' "Profile"; the parity row "Profile"; review findings R5 (a volume PR worth 25 points is easy to game), U4 (private facts in a shared check-in), R1 and U13 (totals on the phone).
- The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`): `drawProfile`, `drawProfilePoints`, `drawLifts`, `openProgress`, `openMotto`. Described, not decided; see the design page.
- NOT VERIFIED: nothing here is built or run.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| Which PRs does the app keep, and who sees them? | `2026-12-05-profile-personal-records` | Lift PRs |
| What does another man see on a profile? | `2026-12-05-profile-what-others-see` | Another man's profile, its rules |
| Progress photos and weigh-ins: in the pilot, and where kept? | `2026-12-05-profile-progress-photos` | Progress photos, private |
