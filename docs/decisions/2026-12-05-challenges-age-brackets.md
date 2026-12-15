---
kind: decision
decision_id: 2026-12-05-challenges-age-brackets
title: Are ranked challenge results grouped by age, and how is his age kept private?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-013 (weekly challenges)
affects: FNS-013, FNS-006
supersedes: none
atlas_item: c-challenges-brackets
code: Challenges-Q1
---

## Question

The prototype ranks each challenge within age brackets (under 30, 30s, 40s, 50s, 60 and over), taken from a birthday each man types into Settings, which every member's phone can read; a man alone in his bracket scores the top. `seed/weekly-challenges.json` proposes the same brackets, counted on the first day of the season. A pilot group has about a dozen men. Are ranked results grouped by age, and how is his age kept private?

- **A.** By the five brackets; the server works out his bracket from his birthday, and only the bracket is shown.
- **B.** One ranking for the whole group, with no age.
- **C.** By bracket, and a bracket with fewer than three men joins the next one up (the oldest joins the next one down); a group with fewer than three in all has one list. Claude's pick.

**Why C:** men are ranked against others near their age where the group is big enough, no bracket holds one man while the group has three or more, and his birthday never leaves the server.

**A in full.** He sees his bracket's standings. It costs a birthday field, the server's bracket, and tests. Later, in a dozen men, most brackets hold one or two, and one man alone scores the top. Privacy: his bracket is shown; his birthday is not. No safety or licence consequence. Scoring: the seed's bracket formula, still S4b's to approve.

**Pros of A:** Ranked by age; his birthday stays hidden.

**Cons of A:** In a dozen men, one man alone can top a bracket.

**B in full.** He sees one list for the group. It costs the least: no birthday at all. Later, older men may rank lower against younger ones. Privacy: no age is held. No safety or licence consequence. Scoring: one ranking.

**Pros of B:** Costs the least; no age held.

**Cons of B:** Older men may rank lower than younger ones.

**C in full.** He sees his bracket, merged with the next if it is too small. For example, with two men under 30 and four in their 30s, the six are one bracket; with two men aged 60 and over, they join the 50s. It costs A and the merge rule, with tests. Later, the merge rule has to be explained to the men. Privacy: as A; in a small group a bracket label still tells others his approximate age. No safety or licence consequence. Scoring: as A, with fewer empty wins.

**Pros of C:** Ranked near his age without one-man brackets · His birthday never leaves the server.

**Cons of C:** The merge rule has to be explained · A bracket label still hints at his age.

## Answer

Not answered yet.

## Consequences

What waits on it: "Standings by age bracket" on the challenges screen in the Atlas, a birthday field in Settings if A or C is chosen, and the standings part of the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. It does not decide points (S4b, B2) and does not approve FNS-013. The app is for adult men; nothing here opens it to younger men.

## Source

The prototype v254 (`myBracket`, `chalStandings`, `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; `seed/weekly-challenges.json` (scoring marked proposed); `AGENTS.md` (adult men's groups; privacy). Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.
