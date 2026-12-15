---
kind: feature-spec
feature_id: FNS-006
status: proposed
risk: high
owner: maintainer
source_ref: claude/s4a-contract
source_sha: 1c1339b25dad47a5760ea7b7eb4ab12fb260c4c4
approved_by: none
test_plan: not written, this is a stub that holds the parked questions until S4a is merged
verified_tests: none
implementation_paths: none
verification: none
---

# S4b: groups, teams, scoring and the first board (stub)

The second half of build step S4. **This is a stub, not a contract to approve.** It holds the questions and constraints that were moved out of [S4a](../sign-in-own-data-sync/requirements.md) on 2026-11-19, so that none is lost. Nothing in it is designed, approved or built.

Companion pages, both stubs: [design](design.md) and [tasks](tasks.md).

> [!IMPORTANT] Parked until S4a is merged
> The maintainer moved every question below to S4b and said not to ask them again until S4a is merged. An agent that reads this page does not raise them before then.

## What S4b is

Groups, teams, scoring and the board: a man joins a group, the server turns his events into points, and he sees a board for his group that the server computed. It starts after S4a is merged, with its own contract, written then.

## What is already decided for it

| Decision | The answer |
|---|---|
| Q2, the board | "Team board is the default view. A selector on the Board switches to an individual ranking of the men in his own group. Each man can hide himself from the individual ranking in Settings; he still counts toward his team. Expanding a team shows each man's total, not a per-category breakdown. Devotional (faith) points count toward the team total only and are never shown per man: not on the individual ranking and not in the expanded team view. A man sees his own." |
| Q3, fasting | "Private by default, an explicit 'ask the brothers to pray' action, no points." |
| Q4, the four Phase 0 decisions | Group isolation, the scoring ledger, membership-document authorization and faith-participation privacy. On `main` they are ADR-0006 to ADR-0009 once pull request #80 merges |
| ADR-0008, membership documents authorize | It stays Proposed until S4b starts (decided 2026-11-19). Whether it becomes Accepted is one of the first things S4b settles |
| Q5, points on screen | Hidden until server scoring exists |
| The ordering rule | R2, decided 2026-11-19; see S4a |
| Standing rules | Group and role authorization is enforced server-side. Scoreboards are server-authoritative. No scoring of spiritual quality and no points for eating less (`AGENTS.md`) |
| Where owner work is done (S4b-Q1) | "A page in the app, reached from Settings and shown only to an account the server marks as owner, where every action is checked on the server." Decided 2026-12-12, option A (record [`2026-12-06-owner-tools-in-the-app`](../../decisions/2026-12-06-owner-tools-in-the-app.md)). What an owner may do and see stays parked (B5) |

## Parked questions

Each is undecided. The numbers are the ones the earlier single draft used, so nothing that cites "B3" changes meaning. B1, B9, B10, B14, B15 and B19 were answered on 2026-11-19 and are in S4a.

| # | Question for the maintainer | What it blocks | A default the earlier draft offered (not a decision) |
|---|---|---|---|
| **B2** | **What is the official rule set, version 1?** Which boxes score, how many points each, and any caps. Q5 calls the prototype's values "preview, not official" | The scoring step, every number on the board, and whether the preview switch (Q5) stays | None |
| **B3** | **What is a team?** Who makes teams inside a group, who puts a man on one, how many men, may a man be on none, may he change. Q2 assumes teams. The Phase 0 branch described them in its own ADR-0009, which Q4 does not carry forward and which is not `main`'s ADR-0009 | The team board, which is Q2's default view | None |
| **B4** | **How is a team's total computed when teams differ in size?** A sum favors the larger team | The team total | None |
| **B5** | **Roles.** The sign-in design names a group owner who can remove a man. What else may an owner do or see, and is there any other role? May an owner see a man's faith participation? | The role on the membership document and any owner-only rule | Owner can remove a member and nothing more; he sees exactly what a member sees |
| **B6** | **How does a man get into a group, and out?** Invite code, link, or added by the owner. Who creates a group. May a man be in more than one group. When he leaves or is removed, do his past points stay in his team's total | The join flow, the Function that writes membership, and what the board shows for a past member | None |
| **B7** | **How late may an event arrive and still count, and how far may its claimed local date be from the time the server receives it?** The date is the phone's (Q9) and a phone's clock can be set | The scoring step's validation. S4a stores events of any date | None |
| **B8** | **Where does "ask the brothers to pray" for a fast go?** Who sees the request, what it says, can he withdraw it | Only the ask action | Leave the action for the step that builds Rally |
| **B11** | **Does "hide me from the individual ranking" also hide his total when a team is expanded?** | What the server writes for a hidden man | None |
| **B12** | **Faith points can be worked out.** A team's total includes faith points; each man's shown total does not. On a small team the difference gives a man's faith points away. They can also be worked out from two totals taken at different times, or from a total together with visible individual scores, even when several men contributed | Whether Q2's "never shown per man" holds in practice | None |
| **B13** | **Which boxes are "faith"?** Is the devotional the only one | Which points are kept out of per-man totals | Devotional only, as Q2's wording says |
| **B16** | **Which terms text and version does the app show**, and must an email address be verified before a man can join a group or have events counted | The agreement text; one validation step. S4a shows a marked placeholder | Verified email before joining a group |
| **B17** | **What do members see of each other?** Display name only, or a picture too | The membership document's fields | Display name only |
| **B18** | **What period does the board cover?** Today, this week, a season, all time. When does a week start, and in whose time zone | The standings documents and when totals stop changing | None |
| **B20** | **Do events sent before scoring exists earn points when it arrives?** S4a puts events on a man's account for weeks before anything scores them. New with the split | Whether scoring starts from a date or from each man's first event | None |

## Constraints the S4b contract must meet

These come from the reviews of the earlier single draft and of the Phase 0 records. They are requirements on a design that does not exist yet.

1. **Nothing about one man that a peer can read may change when he does something private.** This covers per-man documents and any other signal tied to one man. The earlier draft put each man's ledger revision in the standings documents; a peer who saw it move, while the man's shown total did not, learned he had done something private. Revisions stay in server-only data. A team total does change when a man earns faith points, as Q2 says it must; publishing it depends on B12 being answered and on the tests in constraint 7.
2. **Standings are tied to the roster they were computed from.** A calculation that started before a removal or a team change must not publish the old roster afterwards.
3. **Membership is confirmed by the server before any board data is shown.** A removed member who stays signed in and offline must not be shown group data kept on his phone. Removing the membership document stops later server reads; it does not remove what a phone already holds.
4. **"Counted" is written only after scoring has committed**, and the phone has a name for every state the server can write for an event.
5. **A man's events stay under his own path.** They do not move under a group, and no group query returns them.
6. **Scoring runs rule R2's check itself** before it gives credit. S4a's server stores chain lengths without checking them.
7. **Faith points cannot be worked out by a peer** (B12), with tests for a team where one man earned them, for two totals taken at different times, and for a total combined with visible individual scores.

## Proposed addition, 2026-12-06: the campaign and team page

**This section is proposed, not approved, and nothing in it is built.** FNS-006 stays a stub, and the parked questions above stay parked: none of them is asked here. The section was added by the overnight run of 2026-12-06 for the Atlas item `c-team`, at the maintainer's direction that the team and owner areas belong with FNS-006. It says what the first S4b contract would carry for the page, and which questions it leaves to the parked list. The S4b contract, written after S4a is merged, replaces it or takes it in.

**Where the page sits.** Under the Board tab, as v254 places it (a Campaign view beside the individual ranking). That follows decision Q1 (v254 for layout and navigation), not the prototype's rules.

**What the prototype does** (v254; described, not decided): a campaign of six weeks that teams sign up for; a team of six to eight men, raised by a captain who invites brothers who are not on a team yet; the roster locked once the campaign starts; a weekly double of points set by the owner; a bonus of 25 points for a week in which every man on a team checks all his boxes every day; a team chat; and a "Next campaign" card on Today.

**Proposed acceptance**, each subject to the parked questions it names:

1. **Rosters and totals are server data.** A team, its roster and every total on the page are written only by the server; the phone shows what the server computed (ADR-0006, ADR-0007, `AGENTS.md`). They are read only by members of the group they belong to, checked on the server for that group; a member of another group is refused, and a rules test shows it. What a team is and who may join one wait on B3 and B6; what members see of each other waits on B17.
2. **Each man's total, never a breakdown,** and never faith points per man, as Q2 says for an expanded team. How a team's total is computed waits on B4. No roster with totals is shown before the tests of constraint 7 pass, so faith points cannot be worked out from it; how that is met waits on B12.
3. **The roster is the one the totals were computed from** (constraint 2 above). Whether a roster locks at a campaign's start, and whether a man may change team, wait on B3.
4. **No points on screen** until server scoring exists (Q5). The weekly double, the 25-point bonus and any campaign points are part of the official rule set (B2) and are not proposed here.
5. **A team's name and banner** follow record `2026-12-06-team-names`.
6. **No chat of its own.** Whether there is a team chat at all is part of Rally's first-release record (`2026-12-05-rally-first-release`), and this page draws none.
7. **Out of scope:** Paul and Timothy (archived, D3a of 2026-11-30); points for recruiting.

**Parked in S4b, not asked here:** B2 (the rule set, the weekly double, the bonus), B3 (what a team is, its size, the captain, a locked roster), B4 (a team's total), B6 (joining a team), B11 and B12 (hiding a total, faith points worked out), B17 (what members see of each other), B18 (what period the board covers, and so whether there are campaigns of fixed weeks).

## Proposed addition, 2026-12-06: owner tools

**This section is proposed, not approved, and nothing in it is built.** Added with the section above, for the Atlas item `c-owner`. Its one question, where owner work is done, was answered by the maintainer on 2026-12-12 (S4b-Q1, choice A); the answer is in item 2 below.

**What the prototype does** (v254; described, not decided): a Settings row "Owner tools", shown only when a flag on the phone says he is the owner, opens the Paul and Timothy pairs, the reports of Rally posts (keep or remove the post), the campaign settings (sign-up and start dates, the weekly double, team names) and a test date.

**Proposed acceptance:**

1. **The owner role is granted and checked on the server.** No owner action is allowed because a phone says so; a man who is not an owner is refused by the server rules, not only shown nothing (the Atlas item "A non-owner is refused by server rules, not only hidden"). An owner acts only on what the server says he is owner of: an owner from another group is refused, and a rules test shows it, keeping any exception Rally's moderation record approves. What an owner may do and see, and any other role, wait on B5.
2. **Where owner work is done.** Decided 2026-12-12 (record [`2026-12-06-owner-tools-in-the-app`](../../decisions/2026-12-06-owner-tools-in-the-app.md), S4b-Q1, choice A): a page in the app, reached from Settings and shown only to an account the server marks as owner, where every action is checked on the server.
3. **Reports**: who reviews them and what happens to them are as record `2026-12-05-rally-moderation` decides. An owner who reviews one does it on this page (item 2); where any other reviewer that record names does it is left to that record.
4. **Campaign settings** wait on B2, B3 and B18; the page proposes none of its own.
5. **No test date in a release.** The prototype's test date is a development aid; as proposed, no build a man installs carries it.
6. **Out of scope:** the Paul and Timothy pairs (archived, D3a of 2026-11-30).

**Parked in S4b, not asked here:** B5 (roles: what an owner may do or see, and any other role), B2, B3 and B18 (what campaign settings would set).

**Open questions in these two sections:**

| Question | Record | What waits on it |
|---|---|---|
| How does a team get its name and banner? | `2026-12-06-team-names` | Raise a team |

## Evidence and traceability

- **Baseline:** `main` at `1c1339b25dad47a5760ea7b7eb4ab12fb260c4c4`.
- **Decisions:** [Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md), rows Q2, Q3, Q4, Q5. The split into S4a and S4b was decided in conversation on 2026-11-19 and is not on that page yet.
- **Prompts:** [P08](../../reviews/2026-11-10-prototype-to-flutter/prompts/P08-S4-contract-identity-groups-board.md) and [P09](../../reviews/2026-11-10-prototype-to-flutter/prompts/P09-S4-implement-identity-groups-board.md) were written for one S4 and have not been rewritten for the split.
- **Prototype:** not used as a source of rules. The two proposed sections describe v254 (`openRaiseTeam`, `drawCampPage`, `drawTeamPage`, `drawOwner`, the Owner tools page in `versions/app-v254.html` on branch `app/v241-bold`) and take nothing from it as decided.
- **Checks actually run:** `python3 tooling/knowledge/check.py` only.
