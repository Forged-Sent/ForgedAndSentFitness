---
kind: decision
decision_id: 2026-12-06-today-your-two-habits
title: Can he add habits of his own to Today, and who can see them?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002
affects: FNS-002
supersedes: none
atlas_item: c-today-habits
code: Today-Q9
option: A
proposed_by: sfcsmithc-afk
answer_number: 243
updated: FNS-002, FNS-005, docs/architecture/SYSTEM.md
---

## Question

Today shows the program's seven boxes and nothing of his own (FNS-002, approved). In the prototype "Your two" lets him name two habits of his own, "habits you are building, or ones you are putting to death by the Spirit. Example: no scrolling after 9 pm", each a box he checks, worth a point, counted in the ring and in the full-day streak. The prototype keeps the habit names in a place every member can read. A habit put to death can name a sin. Private reflections never appear in a group read (`AGENTS.md`); the streak counts devotional days (Q6); point values stay hidden (Q5). Can he add habits of his own, and who can see them?

- **A.** Up to two habits he names, each a box he checks; the names and the checks stay on his phone, never in a group read, and count in his own ring only. Claude's pick.
- **B.** As A, and once Rally exists he can ask his brothers to stand with him in a post he writes himself; nothing of a habit is copied into it.
- **C.** No habits of his own in the first release.

**Why A:** a man will only write down the sin he is fighting if no one else can read it, and the box still helps him keep at it every day; sharing can come once groups exist.

**A in full.** He sees "Your two" under Today's boxes, two empty slots with an example, a box for each habit he names, and a way to rename or remove one. It costs a small to medium slice: two names kept on the phone like settings, a check per habit per day stored like Today's other boxes, the ring and its count, and tests including close and reopen. Later, if S4a sends his days to his account (FNS-005), the habit names and checks are never part of it. Privacy: never in a group read, a sync, a log line or a score. The phone's own backup copies his database file, as it copies the journal (kept on for the journal by the maintainer on 2026-11-17); whether body data should be kept out of that backup is not decided here. Scoring: none; his ring counts them for him alone, and whether they count toward a full day is the mission-complete record. No safety or licence consequence.

**Pros of A:** He can name the sin he is fighting because no one else can read it · Never synced, shared or scored.

**Cons of A:** Small to medium slice.

**B in full.** He sees A, and under his habits "Ask your brothers to stand with you", which opens an empty ordinary Rally post. It costs A, and once Rally exists (FNS-012, S4b) a way into its post box that passes nothing: no habit name, check, count or source. Later, the post is Rally's, under its rules. Privacy: his habits never leave the phone; only what he writes and sends does. Scoring: none; nothing here proposes points for habits. No safety or licence consequence.

**Pros of B:** As A, plus a way to ask his brothers for support in his own words.

**Cons of B:** Costs A plus a way into Rally · Waits on Rally.

**C in full.** He sees no habits. It costs nothing. Later, they can be added. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** No place for his own daily habits.

## Answer

**A.** Up to two habits he names, each a box he checks; the names and the checks stay on his phone, never in a group read, and count in his own ring only.

Proposed by sfcsmithc-afk in [answer 243](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/243). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "'Your two' habits" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED, and the Atlas item `c-today-habits`. Whether habits count toward the day being complete is asked with the mission-complete record.

This record does not decide the streak (Q6), what S4a sends (FNS-005), or points (S4b), and it does not approve the section.

## Source

FNS-002; Q5 and Q6 on the Decisions page; `AGENTS.md`; the prototype v254 (`drawYours`, `CUSTOM`, `saveHabits`, and `seed/db-rules.json`, where `habits` is readable by every member), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 243](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/243), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
