---
kind: decision
decision_id: 2026-12-06-owner-tools-in-the-app
title: Where do the people who run Forged & Sent do their owner work?
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed team and owner sections of FNS-006
affects: FNS-006, FNS-012
supersedes: none
atlas_item: c-owner-place
code: S4b-Q1
option: A
proposed_by: Chadillac12
answer_number: 188
updated: FNS-006, FNS-012, docs/knowledge/WORK.md
---

## Question

In prototype v254 a Settings row "Owner tools", shown only when a hidden flag on the phone says he is the owner, opens a page with the Paul and Timothy pairs (archived, D3a of 2026-11-30), the reports of Rally posts (keep or remove), the campaign settings (sign-up and start dates, the weekly double, team names) and a test date. Group and role authorization is enforced on the server (`AGENTS.md`), so a hidden flag is not enough. What an owner may do and see, and whether there is any other role, is parked in S4b (B5) and not asked here; who reviews a report is open in record `2026-12-05-rally-moderation`. This asks where that work is done.

- **A.** A page in the app, reached from Settings and shown only to an account the server marks as owner, where every action is checked on the server. Claude's pick.
- **B.** Outside the app: there is no owner page in the app, and owner tasks are scripts kept in the repository, run by the people who run the project.
- **C.** A separate owner page on the web, signed in the same way as the app, with nothing for owners in the app itself.

**Why A:** an owner then works through the same server rules as the men he serves, so what B5 lets him do is what the server lets him do.

**A in full.** An owner sees "Owner tools" in Settings; nobody else sees it, and a man who reaches its address is refused by the server. It costs a role the server grants and checks (with S4b's B5), the page, an action for each owner task once it is decided, and rules tests for every action, refused and allowed. Later, each new owner task is a screen and a rule in the app, and owner pages ship in every release of the app. No privacy consequence beyond what an owner may see, which B5 decides. No safety, scoring or licence consequence.

**Pros of A:** Every owner action goes through the same server rules as the men · Only marked accounts see it; others are refused by the server.

**Cons of A:** Each new owner task is a new screen and rule in the app · Owner pages ship in every app release.

**B in full.** An owner task, such as removing a post or setting a campaign date, is a script in the repository, reviewed like any change and run by someone who runs the project; the men see nothing new in the app. It costs the least to build: scripts limited to the tasks B5 allows, with tests, and steps written down. Later, a script runs with the project's own credentials, so the server rules that check an owner in the app do not apply to it, and keeping to what B5 allows rests on review alone; a script run against the wrong project can change any data. Privacy: the people who run the scripts hold credentials that reach every field the server keeps, whatever B5 lets an owner see in the app. No safety, scoring or licence consequence.

**Pros of B:** Cheapest to build · Nothing new in the app for the men.

**Cons of B:** Scripts run with project credentials, bypassing the owner rules · Keeping to the allowed tasks rests on review alone · Whoever runs scripts can reach every field the server keeps.

**C in full.** An owner signs in on a web page made for owner work; the app has nothing for owners. It costs a second client, its hosting, its sign-in and its own tests, on top of the server rules A needs. Later, two clients to keep in step with every rule. No privacy consequence beyond what an owner may see, which B5 decides. No safety, scoring or licence consequence.

**Pros of C:** Owner work is kept out of the app.

**Cons of C:** A second client to build, host, sign in to and test · Two clients to keep in step with every rule.

## Answer

**A.** A page in the app, reached from Settings and shown only to an account the server marks as owner, where every action is checked on the server.

The maintainer's own answer, [answer 188](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/188), given on 2026-12-12.

## Consequences

What waits on it: the Owner tools screen in the Atlas and the proposed owner section of FNS-006 (`docs/features/groups-teams-board/requirements.md`); and, for reports, where the review that record `2026-12-05-rally-moderation` decides is done (FNS-012). What an owner may do and see (B5) stays parked in S4b.

This record does not approve FNS-006 or FNS-012, and does not decide who is an owner.

## Source

The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the Settings row `set-owner`, `drawOwnerRow`, `drawOwner` and the Owner tools page, described here and not decided. The Atlas item `c-owner` ("The prototype hides them behind a flag. The role must be enforced by server rules, which waits on S4b."). Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-team-and-owner`.

Recorded on 2026-12-12 by the workflow `decision-record.yml` from [answer 188](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/188), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
