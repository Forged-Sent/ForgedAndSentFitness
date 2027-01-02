---
kind: decision
decision_id: 2026-12-06-journal-tags-and-prayers
title: Can he tag his journal entries, and keep a list of what he is praying for?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003
affects: FNS-003
supersedes: none
atlas_item: c-journal-tags
code: Journal-Q7
option: A
proposed_by: sfcsmithc-afk
answer_number: 219
updated: FNS-003
---

## Question

A journal entry holds his words, when he wrote it and the reflection question it answers, and nothing else (FNS-003, approved). In the prototype he can tag an entry with any of eight tags (Workout, Win, Struggle, Family, Work, Grateful, Prayer, God showed me). An entry tagged Prayer waits under "Praying for" until he taps "Mark answered"; it then moves to "Answered" with that date, and he can undo it. While he types, the prototype also reads his words on the phone and, when they sound like a prayer ("pray for", "Lord", "Dear God"), offers "Tag it as a prayer". The journal is private, kept on the phone and never scored (Q8, FNS-003), and private prayers never appear in a group read (`AGENTS.md`). Can he tag his entries, and keep a list of what he is praying for?

- **A.** Eight tags he picks himself, as the prototype has them; an entry tagged Prayer is listed under Praying for until he marks it answered, then under Answered with the date; nothing reads his words to suggest a tag. Claude's pick.
- **B.** As A, and while he types the phone offers the Prayer tag when his words sound like a prayer, as the prototype does.
- **C.** No tags: one switch on an entry, "This is a prayer", which puts it on the Praying for and Answered lists.

**Why A:** it gives him the prayer list the prototype is built around and a way to find his wins and struggles, with nothing in the app reading over his shoulder.

**A in full.** He sees a row of eight tags on the entry page, the tags on each entry in his journal, and two more views on the Journal page, "Praying for" and "Answered", with "Mark answered" and "Undo" on a prayer. It costs a medium slice: the tags and the answered date stored with each entry (a schema change with its migration), the two views, and tests in both stores including close and reopen. Later, each new tag is a change to the list and its tests, and the tags, the answered date and any prayer flag are part of the entry's content: they go through the same text codec as the body, so that encryption (Q8) covers them; a delete clears them with the words, in the same transaction; and the change list still holds none of them. Privacy: on the phone only, never in a group read, a log line or a score. No safety, scoring or licence consequence.

**Pros of A:** Gives him the prayer list and a way to find his entries · Nothing reads his words · Tags stay on the phone and are encrypted with the entry.

**Cons of A:** Medium slice, with a database change · Each new tag is a change to the list and its tests.

**B in full.** He sees A, and a line under the box, "This sounds like a prayer", with one tap to tag it. It costs A and a small rule over what he types, run on the phone. Later, the rule has to be kept in step with how men write their prayers, and it misses or mislabels some. Privacy: his words are read by the app on the phone only and never leave it; some men may not want the app to read them at all. No safety, scoring or licence consequence.

**Pros of B:** Helps him tag prayers with one tap.

**Cons of B:** The app reads his words as he types (on the phone only) · The rule will miss or mislabel some prayers · Costs A plus the rule.

**C in full.** He sees one switch on an entry and the two prayer lists. It costs a small slice: one flag and the answered date per entry, through the codec and cleared on delete, as A. Later, tags added after it need a migration that turns the flag into a Prayer tag on each entry that has it. Privacy as A. No safety, scoring or licence consequence.

**Pros of C:** Small slice: one switch · Keeps the prayer lists.

**Cons of C:** No other tags · Adding tags later needs a migration.

Sharing an entry with a mentor, as the prototype's "Share with my Paul" does, is archived (D3a of 2026-11-30) and is in no choice. Asking his brothers to pray for something is Rally's and S4b's, not the journal's.

## Answer

**A.** Eight tags he picks himself, as the prototype has them; an entry tagged Prayer is listed under Praying for until he marks it answered, then under Answered with the date; nothing reads his words to suggest a tag.

Proposed by sfcsmithc-afk in [answer 219](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/219). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Tags", "Praying for tab" and "Answered tab" items of the Journal page and "Tags on an entry" on the entry page, in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks them BLOCKED; and the Atlas item `c-journal-tags`.

This record does not decide search (proposed in the section), export or the Sabbath self-check (their own records), or anything shared with the group, and it does not approve the section.

## Source

FNS-003 (`docs/features/private-journal/`); Q8 on the Decisions page; `AGENTS.md`; the maintainer's D3a of 2026-11-30 (Paul and Timothy archived); the prototype v254 (`JR_TAGS`, `openJournal`, `drawJournalPage`, `PRAY_RX` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 219](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/219), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
