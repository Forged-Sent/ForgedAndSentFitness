---
kind: decision
decision_id: 2026-12-06-health-what-is-read
title: What does the app read from the phone's health store?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data)
affects: FNS-021, FNS-002, FNS-004
supersedes: none
atlas_item: c-steps-read
code: Steps-Q3
option: B
proposed_by: sfcsmithc-afk
answer_number: 263
---

## Question

The app reads nothing from Apple Health on iOS or Health Connect on Android, and Today's Steps box reads "Not active yet" (FNS-002). In the prototype, steps are typed by hand into the Steps box (up to 200,000), and Settings lists three things a phone app would read from the health store, each switched on by him: steps (to check the Steps box), weight (to check the Weigh-In box on his Sabbath), and workouts (to check the Workout box when a workout is recorded there). The prototype says the numbers are read on his phone only. The Workout box is checked by finishing a workout in the app and by nothing else (FNS-004, approved); whether there is a weigh-in at all is the open record `2026-12-06-today-weigh-in` (pull request #136). Health data is sensitive: what is read is the first thing the phone's own permission screen shows him, and the first thing Apple's and Google's reviews check. What does the app read from the phone's health store?

- **A.** Nothing in the first release: he types his steps into the Steps box, if he wants to.
- **B.** The step count of the day only, after he allows it, read on the phone; he can still type a number if he does not allow it. Claude's pick.
- **C.** Steps, his weight on his Sabbath and recorded workouts, each switched on by him, as the prototype lists them.

**Why B:** steps are the one number the Steps box needs, reading them saves him typing, and asking for nothing else keeps the permission small enough to trust.

**A in full.** He sees the Steps box open a page to type today's steps. It costs a small slice: the page and tests. Later, reading from the health store is added on its own, with its permission and its reviews. Privacy: only what he types, on the phone. Safety: none. Scoring: a typed number is his word (see the scoring record). No licence consequence.

**Pros of A:** Small slice · No new permission or dependency.

**Cons of A:** He has to type his steps.

**B in full.** He sees "Read my steps from Apple Health" (or Health Connect), the phone's own permission screen asking for steps only, and the box filled from the phone; with no permission, the box to type. It costs a medium slice: a health package added as a dependency (the maintainer decides dependencies), the iOS HealthKit capability and its purpose text, Health Connect's permission for steps and a link from its permission screen to the app's privacy policy, and tests with a fake health store. On iOS the phone never tells an app whether he refused: a refusal looks like a day with no steps, so the page says how to change it in the phone's settings. Later, every other type means a wider permission he has to grant again, more text for the stores to review, and its own answers on keeping, seeing and scoring; each is a record of its own. Privacy: one number a day, read on the phone, used for his Steps box and, if record `2026-12-06-health-what-is-kept` keeps a count per day, his own chart; who else sees it is record `2026-12-06-health-who-sees`. Licence and store review: the App Store and Google Play each have their own rules for apps that read health data, a privacy policy that says what is read and why among them, and limits on keeping it in cloud backups and on sharing it with other people; the pull request that builds it reads the rules current then (NOT VERIFIED here).

**Pros of B:** Saves him typing · Asks for steps only, a permission small enough to trust · He can still type if he says no.

**Cons of B:** Medium slice with a new health package · On iOS a refusal looks like a day with no steps.

**C in full.** He sees B, and two more switches: weight and workouts. C is a proposal for later, not buildable as answered here: storing a weight or a recorded workout is something about his body, which FNS-004 as approved does not store, and a recorded workout checking the Workout box changes FNS-004's rule that only finishing a workout in the app does; both need an approved amendment of FNS-004, and each type needs its own answers on keeping, seeing and scoring (as the four records here give for steps), before it is read. A Workout box checked that way would also be a completion event that S4a sends and S4b could score, so its own answer has to cover that. It costs B and much more. Later, three kinds of health data to keep, show and erase. Privacy: his weight is body data, which Q8 keeps on the phone for the pilot and `AGENTS.md` keeps out of group reads; a recorded workout can say where and when he trained if the other app stored a route, which the app must never read. Licence and store review: as B, for three types. Safety: none beyond B.

**Pros of C:** Brings in weight and workouts too, as the prototype lists.

**Cons of C:** Not buildable as answered: needs FNS-004 changed first · Much more cost and a wider permission · Each new type needs its own privacy and scoring answers.

## Answer

**B.** The step count of the day only, after he allows it, read on the phone; he can still type a number if he does not allow it.

Proposed by sfcsmithc-afk in [answer 263](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/263). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Steps box and Settings' health switches in the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED; the Atlas item `c-steps-read`; and a weight read from the health store under the weigh-in record (`2026-12-06-today-weigh-in`, in pull request #136), which leaves it to this question under its choices A and B. A new dependency is the maintainer's decision, made with the pull request that adds it.

This record does not decide what is kept (`2026-12-06-health-what-is-kept`), who sees it (`2026-12-06-health-who-sees`), whether any of it scores (`2026-12-06-health-scoring`), or the step goal (`2026-12-06-steps-goal`), and it does not approve FNS-021.

## Source

FNS-002 (Today's boxes); FNS-004 (the Workout box); Q8 on the Decisions page; `AGENTS.md`; the prototype v254 (`HEALTH_TYPES`, `toggleHealth`, `refreshHealth`, the health bridge note, `openSteps` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; the CARP `health` package's documentation on HealthKit read access (read through Context7 on 2026-12-06). Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 263](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/263), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
