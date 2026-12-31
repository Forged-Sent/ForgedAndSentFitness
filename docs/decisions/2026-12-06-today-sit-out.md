---
kind: decision
decision_id: 2026-12-06-today-sit-out
title: Can he sit out a week, sick or away, without losing his streak?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002
affects: FNS-002
supersedes: none
atlas_item: c-today-sitout
code: Today-Q7
option: B
proposed_by: sfcsmithc-afk
answer_number: 241
updated: FNS-002
---

## Question

The streak is consecutive days with the devotional done (Q6), and nothing holds it (FNS-002, approved). In the prototype, under Today's boxes, "On vacation or sick? Sit out a week" holds his streak for seven days from today: missed days do not break it, he earns no points for boxes he skips, he can still check any box, "I'm back" ends it early, a verse is shown, and his brothers see a "Sitting out" tag by his name, not the reason. FNS-008 (proposed in pull request #109) keeps a rest day taken for pain looking, to anyone else, like any other day. Can he sit out a week without losing his streak, and how often?

- **A.** No sitting out in the first release: the streak counts as Q6 decides.
- **B.** Seven days at a time, at most twice in 90 days and never back to back; his streak is held, only he knows, and he can end it early. Claude's pick.
- **C.** Seven days at a time, as often as he likes; his streak is held, only he knows, and he can end it early.

**Why B:** a man who is sick or travelling should not lose months of faithfulness to a week he could not help, and a limit keeps the exception small; it still changes Q6's streak, which is the maintainer's to change.

**A in full.** He sees what he sees today; a week away ends his streak. It costs nothing. Later, a sit-out can be added. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing; Q6's streak is unchanged.

**Cons of A:** A week away, sick or travelling, ends his streak.

**B in full.** He sees "Sit out a week" under Today's boxes, a page with the dates it covers, and while it runs a card "Sitting out through Dec 13" with a way to say he is back. It costs a small slice: the spans stored on the phone, the limit, the streak rule changed to step over a span, the card, and tests at the week's ends, at the limit and with an early end, including close and reopen. It changes Q6's streak, which is the maintainer's to change, after the answer with prompt P18. A sit-out and a grace reset day (record `2026-12-06-today-grace-reset`) never cover the same day. Later, any shared streak (S4b) has to say how a sit-out counts. Privacy: the spans stay on the phone: never in a group read, on a profile or in what S4a sends (FNS-005), and nobody sees that he is away. Scoring: none. Licence: the verse the prototype shows, if kept, follows Q7 as a whole.

**Pros of B:** A sick or travelling man keeps his streak · The limit keeps the exception small; only he knows.

**Cons of B:** Changes the decided streak rule (Q6) · Small slice with limit and date tests.

**C in full.** He sees B with no limit. It costs B, less the limit. Later, back-to-back weeks can hold a streak with no devotional at all, so the streak no longer means what Q6 says. Privacy as B. Scoring: none. Licence as B.

**Pros of C:** No limit to explain.

**Cons of C:** Back-to-back weeks can hold a streak with no devotional at all · Changes Q6 more than B.

## Answer

**B.** Seven days at a time, at most twice in 90 days and never back to back; his streak is held, only he knows, and he can end it early.

Proposed by sfcsmithc-afk in [answer 241](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/241). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Sit-out card" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED, and the Atlas item `c-today-sitout`. B and C change Q6's streak rule, made after the answer.

This record does not decide grace for a missed day (record `2026-12-06-today-grace-reset`), groups (S4b) or points, and it does not approve the section.

## Source

Q6 on the Decisions page; FNS-002's streak rule; the prototype v254 (`openSitOut`, `outNow`, `OUT_DAYS` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 241](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/241), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
