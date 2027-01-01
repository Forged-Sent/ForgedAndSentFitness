---
kind: feature-spec
feature_id: FNS-013
status: proposed
risk: high
owner: maintainer
source_ref: claude/contract-challenges
source_sha: 4f26f6e301be26dc37a7162fbe8d34181a47e719
approved_by: none
test_plan: rules tests in the emulator for a member, another member, a man of another group and a signed-out client reading and writing attempts and proof; the server refuses an attempt after the cutoff the deadline record sets, tested just before and just after it and through the server function as well as by a direct write; proof visible only to those the viewer record names; scores written only by the server; account deletion removes his attempts and proof; widget tests for each result type, a failed upload, offline and a closed week; text scale 1.3 and 390 by 844 golden images in dark and light
verified_tests: mobile/test/features/challenges/challenge_finder_test.dart, mobile/test/features/challenges/challenge_index_test.dart, mobile/test/features/challenges/challenge_guide_sheet_test.dart, mobile/test/features/challenges/challenge_guide_data_test.dart, mobile/integration_test/challenge_guide_test.dart
implementation_paths: mobile/lib/src/features/challenges, mobile/assets/content/challenge_guide.json, mobile/lib/src/features/workout/presentation/train_page.dart
verification: Pull requests 411 and 414 cover the offline guide, its link on Train and challenge search. Group participation and standings remain proposed.
---

# Weekly challenges

**The offline guide is built. Group participation is proposed and awaits approval.** Drafted by Claude in the overnight run of 2026-12-05 with prompt P08's method, as the maintainer's decision D4 of that day asks: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). The existing decisions below cover the guide. Each open question about participation needs its own decision record.

This contract covers the Atlas item `c-challenges`: the challenge page reached from Train's challenge buttons, its versions and standards, attempts and results, proof, standings and the weekly deadline. Anything that scores waits on S4b (FNS-006) and the Board.

## What is already decided

- **L11** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): `seed/` is the one source of the challenge content (52 weeks, the Family, Iron and Endure slots, the seasons). The content is settled; its scoring in `seed/weekly-challenges.json` reads `"status": "proposed"`.
- **Q1**: Bold Step and the Instagram share are left out until scoring is decided. **Q2**: faith points count toward the team total only. **Q5**: point values are hidden until server scoring exists.
- **`AGENTS.md`**: team challenges and scoreboards are server-authoritative; no spirituality-quality scoring and no points for eating less; private prayers, reflections, nutrition, injuries and body measurements never in group queries; group and role authorization on the server; adult men's groups only.
- **ADR-0007**: clients write facts (attempts), a server function scores them into a ledger. What a rule set, a week and a season are is not decided there.
- **Parked in S4b, not asked here:** B2 (the official rule set and point values), B3 and B4 (teams and team totals), B7 (how late an event may arrive), B12 and B13 (which points can be worked out and which boxes are faith), B18 (the board period).
- **Not decided:** "video proof in the first challenge release". The 2026-11-10 review calls it the approved direction (06-SCREENS-AND-UI, 02-BUILD-PLAN), citing a reconciliation matrix of 2026-10-27 that is not in this repository and was not carried into a record. It is asked below.

## Approved user outcome and scope

[Challenges-Q3 A](../../decisions/2026-12-05-challenges-first-release.md) specifies Family, Iron and Endure. Until S4b scores, he may see only his own results. Standings come with server scoring. The decision does not approve this contract.

In the implemented guide, Find a challenge looks up a title, week number, season, slot or equipment across all 156 entries. Choose Type or Equipment to browse without typing, or use both to narrow a search. Each equipment option matches its entire label, so “None” excludes “Dumbbells or none”. Choosing a result opens that challenge. Clearing the field leaves the filters set. Reset filters keeps the typed words. Cancel returns to the same place in the guide. The app keeps neither his query nor his selection after closing the guide.

The offline guide on Train lets him choose a program week and read its three challenges, including the scaled and alternate versions supplied with the program. A page number does not indicate when the group can submit results. The guide reads no account data, records no choice, and offers no way to enter a result.

Proposed for participation, subject to the remaining decisions and approval of the contract, he enters his result before the week closes and later sees where his group stands.

Proposed acceptance:

1. **The page.** The week's challenges from `seed/`, each with its target, what to record, equipment, scripture, its Standard, Alternate and Scaled versions and its movement standards. The three slots are settled by `2026-12-05-challenges-first-release`, A. Recording instructions come with attempts.
2. **An attempt.** He enters a result in the challenge's own form (time, with an optional stopwatch; reps; rounds and reps; distance; total), picks the version, adds a note, and sends it. His best Standard attempt is the one that counts (the seed's proposal; scoring is S4b's).
3. **Proof.** Whether proof is required is **BLOCKED** on record `2026-12-05-challenges-proof`; who may watch it is **BLOCKED** on record `2026-12-05-challenges-proof-viewers`.
4. **The deadline.** The server accepts an attempt only before the cutoff the deadline record sets, by its own clock, whatever the phone's clock says. When it closes, and whether anything arriving after it counts, is **BLOCKED** on record `2026-12-05-challenges-deadline`.
5. **Standings.** The server works out each standing; the phone only shows it. How men are grouped for ranking is **BLOCKED** on record `2026-12-05-challenges-age-brackets`. Point values stay hidden until S4b (Q5).
6. **Out of scope:** Bold Step (Q1); Protector is outside the three slots in choice A; the Instagram share, the junior challenge (archived, D3a of 2026-11-30), and anything across groups.

## Authorization, privacy and data ownership

| Actor | Resource | Read | Write | Delete |
|---|---|---|---|---|
| The man | His attempts | Yes | Send, while the week is open; the server accepts or refuses it | Whether he may take one back is **BLOCKED** on record `2026-12-05-challenges-withdraw` |
| A member of his group | His results in the standings | Only what the server puts in the standings: his name, result and version; never his note | No | No |
| A member of his group | His proof | Only as record `2026-12-05-challenges-proof-viewers` decides (**BLOCKED**) | No | No |
| A man of another group, or a signed-out client | Anything | **No** | No | No |
| The server | Standings and scores | Yes | Only the server | Only the server |

- Attempts live under the group's path (ADR-0006). A phone never writes an accepted attempt or a score: the server checks membership and the deadline first and only then records the attempt, and only the server scores (ADR-0007).
- His note on an attempt is his alone. Nothing from his private records (prayers, reflections, nutrition, injuries, body measurements) is part of an attempt the group can read; a proof video is his own recording and its viewers are as the viewer record decides.
- A man's birthday, if age brackets are chosen, is his and is never shown; only what the brackets record allows is shared.
- Proof videos show faces, homes and bodies, sometimes of other people. How long they are kept is **BLOCKED** on record `2026-12-05-challenges-proof-keeping`; they are removed with his account.

## Failure, offline and migration behavior

- An attempt has an id made on the phone and is kept on the phone, with its own copy of any proof file, until the server acknowledges it. A retry with the same id after the close returns what the server already accepted; it never makes a second attempt and is never refused for a result accepted in time.
- Offline, he can enter a result and it waits; the page says it is waiting and that the week may close before it is sent. An attempt the server refuses for the deadline says so plainly and is kept on his phone as his own record.
- A failed upload of proof says so and keeps the file.
- Undecided items are BLOCKED above, each with its record.

## Evidence and traceability

- The Atlas: screen `challenges` and Train's "Weekly challenge buttons"; the parity row "Weekly challenges"; review finding L1 (scores computed on the phone; "never port client totals").
- `seed/weekly-challenges.json` (content, and scoring marked proposed); the prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`): `drawChallengePage`, `chalIsOpen`, `chalStandings`, `openChalProof`, `openChalShare`. Described, not decided; see the design page for what not to copy.
- The offline guide tests compare all 156 challenges with the source. They exercise week selection, keyboard focus, return to Train, large text and light and dark images. Physical phone and screen reader behavior remain unverified.
- Group attempts, proof, deadlines, scoring and standings are unbuilt. Their rules and server behavior remain unverified.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| Is video proof required? | `2026-12-05-challenges-proof` | Proof, storage, the ranked standings |
| Who may watch a man's proof? | `2026-12-05-challenges-proof-viewers` | Proof rules, the standings page |
| When does the week close? | `2026-12-05-challenges-deadline` | The server's deadline check |
| How are men grouped for ranking? | `2026-12-05-challenges-age-brackets` | Standings, the birthday field |
| May a man take back an attempt? | `2026-12-05-challenges-withdraw` | Remove, and standings during the week |
| How long is a proof video kept? | `2026-12-05-challenges-proof-keeping` | The storage lifecycle for proof |
