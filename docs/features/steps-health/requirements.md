---
kind: feature-spec
feature_id: FNS-021
status: proposed
risk: high
owner: maintainer
source_ref: claude/contract-steps
source_sha: c41f76bf58667cdd192d6ed76d9919624f31e3a6
approved_by: none
test_plan: the Steps box with a typed count and with a count read from a fake health store, a refusal on iOS that looks like no steps and on Android that is reported, close and reopen on a real SQLite file, the step goal as its record says, nothing from this contract in a group read, a sync request, a log line, a crash report, the scoring ledger or any server function, an export only as its record says, a second profile on the same phone sees nothing of the first, text scale 1.3 and 390 by 844 golden images in dark and light
verified_tests: none
implementation_paths: none
verification: none
---

# Steps and health data

**Proposed, not approved, and not built.** Drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as the maintainer's decision D4 of 2026-12-05 asks for the areas of the app that had no contract: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-steps`: Today's Steps box, which reads "Not active yet"; the steps chart on Train; and any connection to the phone's health store (Apple Health on iOS, Health Connect on Android), which in the prototype is a set of switches in Settings with nothing behind them. Health data is sensitive. What is read, what is kept, who can see it and whether it can count toward a score are each an open record below, with its privacy consequence stated. Two of them are decided (2026-12-26): once groups exist his group may see his daily step count, and the server may score his steps with a capped bonus. Apart from what those two records allow, nothing from this contract reaches his group, the project's servers or S4a's sync, and the rest is proposed until its record is decided.

## What is already decided

- **[Private data never becomes a scoring input by default](../../decisions/2026-10-27-private-data-is-never-a-scoring-input-by-default.md):** the maintainer's decision of 2026-10-27, recorded on 2026-12-07. It allows a later decision to make an exception for data it names: [`2026-12-06-health-scoring`](../../decisions/2026-12-06-health-scoring.md) makes one for steps (below). It says nothing about group visibility or sync, which are asked in their own records.
- **Who sees his steps** ([`2026-12-06-health-who-sees`](../../decisions/2026-12-06-health-who-sees.md), C, decided 2026-12-26): once groups exist (S4b), his group may see his daily step count.
- **Steps and scoring** ([`2026-12-06-health-scoring`](../../decisions/2026-12-06-health-scoring.md), C, decided 2026-12-26): the box and a step bonus, adapted from the prototype, worked out on the server from the daily count, with a cap S4b sets. As its choice says, this is an exception to Q8's rule for body data and to the 2026-10-27 default, for the daily count and the Steps check only.
- **Q8** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): journal and body data are kept on the phone for the pilot, with a manual export, designed so that sync and encryption can come later.
- **Q5**: point values are hidden until server scoring exists. **Q6**: the streak counts days with the devotional done. **Q9**: the day boundary is the phone's local date.
- **ADR-0007**: scores come only from the server's ledger; a phone never writes a score.
- **`AGENTS.md`**: injuries and body measurements never appear in group queries; no points for eating less; group and role authorization on the server.
- **FNS-004** (approved): the Workout box is checked by finishing a workout in the app and by nothing else, and the app stores nothing about his body. Keeping a step count or a check made from one, typed or read, is an exception to that rule for steps alone; the kept record asks it, and FNS-004 is amended after the answer.
- **The maintainer's rule on body data**, as FNS-007 and FNS-008 quote it (proposed in pull request #109): "Injuries, symptoms, pain reports, body measurements and screening answers are private. They stay on the device unless I decide otherwise, and must never appear in group queries or scoreboards."
- **The maintainer's decision of 2026-11-30 (D3):** the prototype shows what the finished app contains; how it behaves is decided only by a record or an approved contract.

Proposed elsewhere and not decided: the S4a contract (FNS-005) sends his days to his own account; what a day carries is its question. Whether there is a weigh-in is the open record `2026-12-06-today-weigh-in` (pull request #136).

## Approved user outcome and scope

None yet. Proposed: a man sees his steps for the day in the Steps box, typed or read from his phone as he chooses, against a goal, and a chart of his week on Train. Once groups exist, his group sees his daily count and his steps earn points with a capped bonus, as the two decided records say; nothing else of it is seen by anyone or scored.

Proposed acceptance, for whatever the records choose:

1. **The Steps box.** Approving this contract turns the Steps box on: it stops reading "Not active yet" and counts in his ring as Today's active boxes do (a change to what FNS-002 shows, made with the approval); with the Q5 preview switch on it shows the seed's value under "Points: preview, not official", as other boxes do, and nothing is earned. On Today the box opens a page with today's steps. How it checks is **BLOCKED** on record `2026-12-06-steps-goal`: against a goal (A or B), or by his own tap with no number (C). Whether the phone's count is read is **BLOCKED** on record `2026-12-06-health-what-is-read`; which count stands when he has typed one and the phone has one too is **BLOCKED** on record `2026-12-06-steps-typed-and-read`. Whether typing uses FNS-009's keypad is in FNS-009's own list of open items (pull request #109), which that pull request owns, and is not settled here. Whether the Steps box counts toward a full day is the Today record `2026-12-06-today-mission-complete` (pull request #136); the ring is his own view on the phone.
2. **Reading from the health store.** Only after he allows it, by the phone's own permission screen, asked when he first turns it on and never at launch; only the types the record allows; read on the phone; never written back. On iOS the phone does not tell an app whether he refused, so a refusal looks like a day with no steps, and the page says where to change it. On Android, Health Connect says, and the page offers the box to type. Whether the health store is there at all is checked on the device when the app runs, not assumed from the kind of device.
3. **What is kept:** **BLOCKED** on record `2026-12-06-health-what-is-kept`.
4. **The steps chart** on Train, proposed: each day of the week as a bar, with the goal that applied that day as a line if the goal record gives one, and the week's total beside the week before, from what is kept. It exists only if the kept record keeps a count per day.
5. **Who sees it:** decided by [`2026-12-06-health-who-sees`](../../decisions/2026-12-06-health-who-sees.md) (C): once groups exist, his group may see his daily step count. Until S4b builds groups, nobody but he. The goal, the source, the reading switch and the permission state are never shown to anyone.
6. **Scoring:** decided by [`2026-12-06-health-scoring`](../../decisions/2026-12-06-health-scoring.md) (C): the Steps box and a step bonus, worked out on the server from the daily count, with a cap S4b sets (S4b's rule set, FNS-006, B2). The phone never works out a point (ADR-0007). Until S4b's server scoring exists, nothing from this contract counts toward any score and the Steps box counts toward his own ring only, as Today's boxes do. The bonus needs a goal that is a number, which waits on record `2026-12-06-steps-goal`.
7. **Turning it off.** A switch in Settings stops all reading at once; what happens to what was already read is as record `2026-12-06-health-what-is-kept` says. Settings is a contract of its own, written separately; this contract needs one switch in it.
8. **Out of scope:** weight, workouts, heart rate, sleep and every other type, each a record of its own before it is read (choice C of the read record names weight and workouts); a route or a place from any workout; anything written to the health store; anything across groups.

## Authorization, privacy and data ownership

| Actor | Resource | Read | Write | Delete |
|---|---|---|---|---|
| The man, on his phone | His step counts, goal and box | Yes | Yes, by typing or by the health store if he allows it | With his data, when he erases it |
| The phone's health store | His steps | The app reads only the types he allowed, only on his phone | Never written by this app | Not by this app |
| A member of his group | His daily step count, once S4b builds groups | **Yes**, as record `2026-12-06-health-who-sees` decided (C); nothing else from this contract | No | No |
| The project's server | Anything from this contract | **No**, unless the records together allow one named field for one named purpose (below) | No | No |
| The scoring ledger | His daily count and the Steps check, once S4b's scoring exists | **Yes**, as record `2026-12-06-health-scoring` decided (C), with a cap S4b sets; nothing else from this contract | Only the server | No |

- **Private fields:** the step count, its source (typed or read), the goal, the box's check for steps, and whether he turned reading on. None of them is in a group document, a group query, a log line, a crash report, an analytics event or a notification, and none is sent with his days (FNS-005). The two exceptions are the ones decided below: the daily count to his group, and the daily count and the check to the scoring ledger, both only once S4b exists.
- **When something may leave the phone.** Only one named field, for one named purpose, and only when every record it touches allows it:
  - the Steps check and the daily count, to his group: **allowed** since `2026-12-06-health-who-sees` was decided C (2026-12-26), once S4b builds groups;
  - the check, to the scoring ledger: **allowed** since `2026-12-06-health-scoring` was decided C (2026-12-26), once S4b's scoring exists;
  - the daily count, to the scoring ledger: **allowed** by `2026-12-06-health-scoring` C with `2026-12-06-health-who-sees` C, once S4b's scoring exists and only with a goal that is a number (`2026-12-06-steps-goal` A or B, still open);
  - the daily count, to his own account: `2026-12-06-health-what-is-kept` C, with the maintainer's explicit exception to Q8.
  Any other combination is not built. The goal, the source, the reading switch, the permission state and anything for diagnostics never leave in any combination. For a count read from the health store, each use also has to fit the store's own rules and his consent, checked by the pull request that builds it.
- **Not one of Today's completion events.** The Steps box's check is kept in this contract's own store and never enters S4a's outbox; FNS-005 (proposed) has to list the Steps box as kept on the phone before it is built, and a test checks the outbox.
- **Phone backups.** Under the kept record's picks the store is one the phone does not back up, kept apart from the main database file, whose backup stays as approved for the journal (2026-11-17); a new phone then starts with no step history.
- **Owner:** before sign-in, the local profile (Q10). A second profile on the same phone sees nothing of the first.
- **Export and erase:** proposed, no step data (count, check, goal, source or reading switch) in any export: the journal export record (`2026-12-06-journal-export`, pull request #134) keeps them out in its pick, and its choices B and C, which list the boxes he checked, are to leave the Steps check out too. Whether steps ever join an export is asked when an export of his data is built. Erased with his data, and read counts on their own as the kept record says.
- **Where each field is kept.** The count (typed and read, apart), its source, the check, the goal and its dated changes, the reading switch and any cached permission state all live in the steps store, outside the main database file, its side files and the phone's backup and device transfer; the backup and restore behaviour is checked on both platforms before anything claims they stay on one phone.
- **Profiles.** Reading belongs to one app profile: the switch is per profile, and on a switch of profile the new profile reads nothing until it turns reading on itself, even while the phone's permission is still granted; a second profile sees neither the first's counts nor a fresh read made for it.
- **Negative tests:** apart from the daily count and the Steps check the two decided records allow after S4b, nothing from this contract in any group read, sync request, S4a outbox, log line, crash report, analytics event, notification, scoring ledger write or server function; for each exception a record allows, exactly the named field to the named place and nothing else (no goal, source or permission state); nothing read from the health store beyond the types allowed; nothing written to the health store; a profile switch with the permission still granted reads nothing for the new profile.

## Failure, offline and migration behavior

- Everything here works with no network: the health store is on the phone.
- The health store is not there on the device, as the app finds when it runs (for example an Android phone without Health Connect, or the web preview): the page offers the box to type and says nothing about health.
- He takes the permission back in the phone's settings: the app reads nothing more, what was read is kept or erased as the kept record says, and the page offers the box to type.
- A count that cannot be stored says "That did not save. Try again." and the box shows what is stored.
- The day boundary is the phone's local date (Q9): a count read after midnight belongs to the new day.
- New data in his database file is a schema change, with a migration tested from every earlier version, as S2 and S3 did.
- Accessibility: the box, the page and the chart have labels a screen reader reads, numbers read as numbers, and nothing overflows at text scale 1.3.

## Evidence and traceability

- The Atlas: the blocker `c-steps`, Today's "Steps box" and Train's "Steps chart" in `docs/architecture/explorer/page-flow.json`.
- The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`): `openSteps`, `drawStepsChart`, `STEPS_GOAL`, `stepBonus`, `HEALTH_TYPES`, `toggleHealth`, `refreshHealth` and its health bridge note. Described, not decided; see the design page for what not to copy.
- Review finding R6 (`docs/reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md`): the step bonus has no ceiling and steps can be typed.
- NOT VERIFIED: nothing here is built or run. The platform facts on the design page were read from a package's documentation on 2026-12-06, not tried on a phone.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| What does the app read from the phone's health store? | `2026-12-06-health-what-is-read` | The permission, the reading, Settings' switch, a new dependency |
| What does the app keep of his steps, and where? | `2026-12-06-health-what-is-kept` | The store, the steps chart, what S4a may send |
| What step goal checks his Steps box? | `2026-12-06-steps-goal` | The Steps box |
| When he has typed a count and the phone has one too, which counts? | `2026-12-06-steps-typed-and-read` | The Steps box, if steps are read |

Order: the read record first; the others hold whatever it chooses.

Decided since this contract was drafted, and applied above: [`2026-12-06-health-who-sees`](../../decisions/2026-12-06-health-who-sees.md) (C) and [`2026-12-06-health-scoring`](../../decisions/2026-12-06-health-scoring.md) (C), both on 2026-12-26.
