---
kind: decision
decision_id: 2026-12-05-profile-what-others-see
title: What does another man in his group see on his profile?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-014 (profile)
affects: FNS-014, FNS-006
supersedes: none
atlas_item: c-profile-visibility
code: Profile-Q4
---

## Question

In the prototype a man's profile shows any member his banner, mission, streak, week points, PRs and a breakdown of his points by category. Q2 says a man's total, never a breakdown, is shown, and faith points are never shown per man. His streak counts days with the devotional done (Q6), so showing it shows his faith participation day by day. Whether a picture is shown is parked for S4b (B17). What does another man see on his profile?

- **A.** His name, his picture if B17 allows, and his mission line as the mission-line record decides. Claude's pick.
- **B.** A, with his total for this week and the PRs he chose to share, never broken down.
- **C.** B, with his streak, which needs Q2 and ADR-0009 changed first.

**Why A:** a brother knows who he is without the profile becoming a scoreboard or a record of his devotions.

**A in full.** He sees a short card for each brother; whether it carries the mission line, and when, follows record `2026-12-05-profile-mission-line`, for A, B and C alike. It costs one server document per member with those fields, and rules tests. Later, more can be shown by choice. Privacy: the least shared. No safety or licence consequence. Scoring: none shown.

**Pros of A:** The least shared · The profile does not become a scoreboard or a record of his devotions.

**Cons of A:** Less for brothers to see.

**B in full.** He also sees a brother's week total and shared PRs. The total shown for one man leaves out faith points, as Q2 says. It costs a server projection of that total and the shared PRs, and B11 (hiding his total) applies. Later, a team total includes faith points and the totals shown for each man do not, so on a small team the two side by side can let others work a man's faith points out (B12). The total for one man is therefore shown only once the parked question B12 is answered in a way that stops that, with a test on the smallest team S4b allows. Privacy: more shared, with no breakdown. Scoring: server totals only. No safety or licence consequence.

**Pros of B:** Brothers see his week total and the PRs he chose.

**Cons of B:** On a small team, others can work out his faith points · More server work.

**C in full.** He also sees a brother's streak. It costs B and the streak in the projection. Later, a streak shows on which days a man did his devotional, which Q2 and ADR-0009 keep from being shown per man, so choosing C changes those two decisions: a record that supersedes them is written first, and the contract names it before anything is built. Privacy: faith participation shown per man. No safety or licence consequence.

**Pros of C:** Brothers also see his streak.

**Cons of C:** Shows faith participation per man · Needs Q2 and ADR-0009 changed first.

## Answer

Not answered yet.

## Consequences

What waits on it: another man's profile (the "Banner" and "Stats" items on the profile screen in the Atlas; whatever is chosen, no man sees another's points broken down, by Q2) and the visibility part of the proposed contract FNS-014 (`docs/features/profile/requirements.md`), which marks this BLOCKED. Nothing is built before S4b's groups exist. It does not decide pictures (B17) or hiding a total (B11), and does not approve FNS-014.

## Source

Q2, Q5 and Q6 on the Decisions page; ADR-0009; the prototype v254 (`drawProfile`, `drawProfilePoints` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; the S4b stub (FNS-006). Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-profile`.
