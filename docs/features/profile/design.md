# Profile design (proposed)

Design page for [FNS-014](requirements.md). **Proposed, not approved, and not built.** Everything here is a proposal for the implementing pull requests to confirm or change in review.

## Shape

- His own profile reads the phone's own data through repositories (ADR-0005): his streak from Today, his lifts from the workout store (FNS-004).
- Another man's profile reads one server document per member under the group's path (ADR-0006), written only by the server from what he chose to share and what the visibility record allows.
- Photos and weigh-ins, if kept, follow their record; on the phone they sit in the app's own storage, in the phone's encrypted backup ([record](../../decisions/2026-12-07-body-data-in-the-phones-encrypted-backup.md)) and in its export (Q8's pattern).

## What the prototype does

Observations of v254, not decided behavior. Some are choices in the open records; the others the proposal does not take up:

- **Two unrelated systems called "PR"**: lifts a man types in, shared with the group and shown on the Board's lift boards; and records worked out when a workout is finished, worth 25 points each, written into a document the group reads (finding U4), and easy to game by volume (finding R5).
- **Another man's points broken down by category** (`drawProfilePoints`), against Q2.
- **A streak, week points and totals for other men worked out on the phone** (R1, U13), and a streak that counts every box, not the devotional (Q6).
- **The mission line, and his profile photo and banner, shown to every member by default**, with no moderation (U7). Progress photos are marked "Private to you." For the mission line, sharing with his group is now decided (record `2026-12-05-profile-mission-line`, A), with the box warning him before he writes, which the prototype does not; whether a line can be reported or moderated (U7) is not decided by it.
- **Points for naming who invited him**, which anyone can claim.

## Options

The choices for each open question, with their costs, are in the records listed on the requirements page. Claude's picks there are recommendations only.
