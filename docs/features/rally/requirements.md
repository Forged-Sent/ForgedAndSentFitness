---
kind: feature-spec
feature_id: FNS-012
status: proposed
risk: high
owner: maintainer
source_ref: claude/contract-rally
source_sha: 4f26f6e301be26dc37a7162fbe8d34181a47e719
approved_by: none
test_plan: rules tests in the emulator for a member, another member, a man of another group, a signed-out client and a removed member reading, writing, editing, deleting and reporting posts and replies; a blocked man as the block record says; report reaches the reviewer the moderation record names; the Rally Call box confirmed by the server once a day if the box record says so; account deletion removes his posts, replies and media; widget tests for post, reply, report, block, failure and offline; text scale 1.3 and 390 by 844 golden images in dark and light
verified_tests: none
implementation_paths: none
verification: none
---

# Rally: the group's room

**Proposed, not approved, and not built.** Drafted by Claude in the overnight run of 2026-12-05 with prompt P08's method, as the maintainer's decision D4 of that day asks: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-rally`: the Rally tab (today a titled placeholder), its own compact header, the Rally Call box on Today, and "Share to Rally" from a workout. Rally waits on S4b (FNS-006): there is no group to post to until groups and membership exist.

## What is already decided

- **Q1** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): v254 for layout and navigation; `main`'s behavior for saves and privacy. v254's Bold Step and Instagram actions are left out until scoring is decided.
- **Q2**: the board is team-first; faith points count toward the team total only.
- **Q4**: ADR-0006 (every shared document lives under its group's path; cross-group feeds are off), ADR-0007 (clients write facts, a server function writes scores), ADR-0008 (membership documents; proposed until S4b starts) and ADR-0009 (sharing is an explicit, revocable action per item; push messages carry no private text) carry forward.
- **Q5**: point values are hidden until server scoring exists.
- **`AGENTS.md`**: group and role authorization is enforced on the server; private prayers, reflections, nutrition, injuries and body measurements never appear in group queries; scoreboards are server-authoritative; adult men's groups only, nothing for youth by default.
- **Where owner work is done** (S4b-Q1, decided 2026-12-12, option A, record [`2026-12-06-owner-tools-in-the-app`](../../decisions/2026-12-06-owner-tools-in-the-app.md)): "A page in the app, reached from Settings and shown only to an account the server marks as owner, where every action is checked on the server." So an owner who reviews a report does it there. Who reviews a report is open in record `2026-12-05-rally-moderation`, and where any reviewer it names who is not an owner does it is left to that record.
- **Parked in S4b, not asked here:** B5 (what an owner may do and see), B8 (where "ask the brothers to pray" goes), B17 (what members see of each other).

## Approved user outcome and scope

None yet. Proposed: a man posts to his own group, reads and answers his brothers, and can report a post and block a man. His group's feed is seen by his group only; whether a reviewer outside the group may read a reported post is **BLOCKED** on record `2026-12-05-rally-moderation`.

Proposed acceptance:

1. **Post and reply.** He writes a post to his group, or a reply; he edits or deletes his own. The prototype allows 1,000 characters for a post and 500 for a reply; those limits are proposed here, not decided. Only members of his group can read the feed (ADR-0006); the one possible exception, a reviewer reading a reported item, is **BLOCKED** on record `2026-12-05-rally-moderation`. What a post may contain besides text is **BLOCKED** on record `2026-12-05-rally-post-contents`.
2. **Report and block work, from the first release.** Every post and reply has Report and Block in its menu. What a report does and who reviews it is **BLOCKED** on record `2026-12-05-rally-moderation`; an owner who reviews one does it on the Owner tools page in the app (record `2026-12-06-owner-tools-in-the-app`, choice A), and where any other reviewer that record names does it is left to that record. What Block does is **BLOCKED** on record `2026-12-05-rally-block`.
3. **The Rally Call box.** Whether and how posting checks Today's Rally Call box is **BLOCKED** on record `2026-12-05-rally-call-box`.
4. **What the first release holds** (reactions, mentions, the tag bell, team chat, the unread badge): **BLOCKED** on record `2026-12-05-rally-first-release`. Team chat also waits on what a team is (S4b, B3).
5. **How long posts and media are kept:** **BLOCKED** on record `2026-12-05-rally-keeping`.
6. **Share to Rally** from a workout is an explicit act he chooses each time (ADR-0009); what the shared card shows belongs to the workout page's contract (Atlas item `c-workout`).
7. **Out of scope:** the Instagram share and Bold Step (Q1); Paul and Timothy mentoring (archived, D3a of 2026-11-30); anything across groups.

## Authorization, privacy and data ownership

| Actor | Resource | Read | Write | Delete |
|---|---|---|---|---|
| A member of the group | Posts and replies of his group | Yes | His own | His own |
| Another member of the same group | His posts | Yes | No | No |
| A man of another group | Any of this group's posts | **No** | No | No |
| A signed-out client | Any post | **No** | No | No |
| A man removed from the group | The group's posts | **No**, from the moment the server removes him | No | His own, by deleting his account |
| The reviewer the moderation record names | A reported post | Only that post, and only as record `2026-12-05-rally-moderation` decides (**BLOCKED**); never the group's feed | Removal of that post, as that record decides (**BLOCKED**) | As that record decides |

- Every rule is enforced by server rules with negative tests in the emulator (ADR-0002, ADR-0006, ADR-0008), never by the app alone.
- The app never puts anything from his private records (private prayers, reflections, nutrition, injuries, body measurements, fasting) into a post, a reply or a card it makes for him, and no group query returns those records. What a shared workout card holds is the workout page's contract (Atlas item `c-workout`); this contract requires only that it hold nothing from those records. Sharing a card is his explicit act each time (ADR-0009). Negative tests check each kind of card the first release has. What he types himself is his own words.
- A notification about a post carries no text of the post (ADR-0009).
- Deleting his account removes his posts, replies, reactions and media.

## Failure, offline and migration behavior

- A post is written with an id made on the phone, so a retry never makes two posts. Until the server has it, it shows as sending, and it is kept on the phone with its id and words, so it survives the app being closed; a post that fails says so and keeps his words. If the server already has a post with that id from him, the post counts as sent.
- Reading Rally needs the network; with none, the page says so and shows nothing stale as current. The feed is not copied into the app's own database (07-ARCHITECTURE: "Do not mirror feeds into Drift").
- Accessibility: every control is labelled; text scale 1.3 does not cut text.
- Undecided items are BLOCKED above, each with its record.

## Evidence and traceability

- The Atlas: screen `rally` and the items blocked by `c-rally` in `docs/architecture/explorer/page-flow.json`; the parity row "Rally"; review findings U7 and L3 (report and block unreachable), I4 (media deletion promised with no code), J5 (the server derives the check-in credit from the post).
- The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`): `drawFeed`, `submitPost`, `rlMenu`, `B.report`, `drawOwner`. Described, not decided; see the design page for what not to copy.
- NOT VERIFIED: nothing here is built or run.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| What does the first release of Rally hold? | `2026-12-05-rally-first-release` | Reactions, mentions, tag bell, team chat, unread badge |
| What may a post contain? | `2026-12-05-rally-post-contents` | Media in posts, storage rules, the size limits |
| Who reviews a report, and what does it do? | `2026-12-05-rally-moderation` | Report, the reviewer's screen, store requirements |
| What does Block do? | `2026-12-05-rally-block` | Block, the rules that read it |
| How long are posts and media kept? | `2026-12-05-rally-keeping` | Storage lifecycle, the Terms text, account deletion |
| Does a post check the Rally Call box? | `2026-12-05-rally-call-box` | Today's Rally Call box, and a server function if the record chooses one |
