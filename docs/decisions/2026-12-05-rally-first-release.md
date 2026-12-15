---
kind: decision
decision_id: 2026-12-05-rally-first-release
title: What does the first release of Rally hold besides posts, replies, report and block?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-012 (Rally)
affects: FNS-012
supersedes: none
atlas_item: c-rally-scope
code: Rally-Q3
---

## Question

The prototype's Rally has posts, replies, two reactions (held down to pick), mentions with a picker, a tag bell listing posts that mention him, an unread badge on the tab, editing, and team chat channels. The proposed contract FNS-012 puts posts, replies, report and block in the first release. What else does it hold?

- **A.** Nothing else: posts, replies, report and block. Claude's pick.
- **B.** A, with reactions and mentions inside his group.
- **C.** The prototype as it is: B, with the tag bell, the unread badge and team chat channels (editing is already in the proposed baseline).

**Why A:** it is the smallest first room to build and to moderate; its safeguards are the moderation, block and keeping records, and each later part can be asked about with the room in use.

**A in full.** He sees his group's posts, writes and answers, and can report and block. It costs the rules, the feed, the composer and moderation. Later, reactions and mentions are added to a room that exists. No privacy, safety, scoring or licence consequence beyond the contract's.

**Pros of A:** The smallest room to build and moderate · Later parts can be judged with the room in use.

**Cons of A:** No reactions or mentions at first.

**B in full.** He also sees two reactions on a post and can name a brother with "@". It costs a reaction per man per post, a member picker limited to his group, and tests. Later, a mention that notifies needs push messages with no text of the post (ADR-0009). Privacy: the picker shows only his own group. Safety: a mention can be unwelcome; block, as its record decides, covers it. No scoring consequence while reactions earn nothing. No licence consequence.

**Pros of B:** Adds reactions and mentions.

**Cons of B:** More to build · A mention can be unwelcome.

**C in full.** He sees what the prototype shows. It costs B, push notifications for the tag bell, an unread count, and team chat, which needs "what is a team" answered first (S4b, B3) and is its own area (Atlas item `c-team`). Later, more for every rule to cover. Privacy: team chat is a smaller room inside the group, with its own rules. Safety: a second room needs report and block too. Scoring: none, though an unread badge pulls him back to the app. No licence consequence.

**Pros of C:** Everything the prototype shows.

**Cons of C:** Needs push, unread counts and team chat · Team chat waits on S4b · A second room needs its own moderation.

## Answer

Not answered yet.

## Consequences

What waits on it: reactions, mentions, the tag bell and the unread badge on the Rally screen in the Atlas, and the scope part of the proposed contract FNS-012 (`docs/features/rally/requirements.md`), which marks this BLOCKED. Nothing in Rally is built before S4b's groups exist.

This record does not decide what a post may contain, moderation, block, keeping or the Rally Call box (each its own record), and it does not approve FNS-012.

## Source

The Atlas screen `rally` and its items; the prototype v254 (`drawFeed`, `openReactPicker`, `attachMentions`, `drawTagBells`, `openTeamChat` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; the S4b stub (FNS-006) for B3. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-rally`.
