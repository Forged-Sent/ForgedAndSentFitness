---
kind: decision
decision_id: 2026-12-06-health-what-is-read
title: What does the app read from the phone's health store?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data)
affects: FNS-021, FNS-002, FNS-004
supersedes: none
atlas_item: c-steps-read
---

## Question

The app reads nothing from Apple Health on iOS or Health Connect on Android, and Today's Steps box reads "Not active yet" (FNS-002). In the prototype, steps are typed by hand into the Steps box (up to 200,000), and Settings lists three things a phone app would read from the health store, each switched on by him: steps (to check the Steps box), weight (to check the Weigh-In box on his Sabbath), and workouts (to check the Workout box when a workout is recorded there). The prototype says the numbers are read on his phone only. The Workout box is checked by finishing a workout in the app and by nothing else (FNS-004, approved); whether there is a weigh-in at all is the open record `2026-12-06-today-weigh-in` (pull request #136). Health data is sensitive: what is read is the first thing the phone's own permission screen shows him, and the first thing Apple's and Google's reviews check. What does the app read from the phone's health store?

- **A.** Nothing in the first release: he types his steps into the Steps box, if he wants to.
- **B.** The step count of the day only, after he allows it, read on the phone; he can still type a number if he does not allow it. Claude's pick.
- **C.** Steps, his weight on his Sabbath and recorded workouts, each switched on by him, as the prototype lists them.

**Why B:** steps are the one number the Steps box needs, reading them saves him typing, and asking for nothing else keeps the permission small enough to trust.

**A in full.** He sees the Steps box open a page to type today's steps. It costs a small slice: the page and tests. Later, reading from the health store is added on its own, with its permission and its reviews. Privacy: only what he types, on the phone. Safety: none. Scoring: a typed number is his word (see the scoring record). No licence consequence.

**B in full.** He sees "Read my steps from Apple Health" (or Health Connect), the phone's own permission screen asking for steps only, and the box filled from the phone; with no permission, the box to type. It costs a medium slice: a health package added as a dependency (the maintainer decides dependencies), the iOS HealthKit capability and its purpose text, Health Connect's permission for steps and a link from its permission screen to the app's privacy policy, and tests with a fake health store. On iOS the phone never tells an app whether he refused: a refusal looks like a day with no steps, so the page says how to change it in the phone's settings. Later, every other type is a record of its own. Privacy: one number a day, read on the phone; what is kept and who sees it are the records `2026-12-06-health-what-is-kept` and `2026-12-06-health-who-sees`. Licence and store review: the App Store and Google Play each have their own rules for apps that read health data, a privacy policy that says what is read and why among them; the pull request that builds it reads the rules current then, and nothing read is used for anything but his own boxes.

**C in full.** He sees B, and two more switches: weight and workouts. It costs B and more: two more permissions, a weigh-in to fill (which waits on its own record), and a rule for a workout recorded by another app, which FNS-004 as approved does not let check the Workout box; that rule would change after the answer, with prompt P18. Later, three kinds of health data to keep, show and erase. Privacy: his weight is body data, which Q8 keeps on the phone for the pilot; a recorded workout can say where and when he trained if the other app stored a route, which the app must not read. Licence and store review: as B, for three types. Safety: none beyond B.

## Answer

Not answered yet.

## Consequences

What waits on it: the Steps box and Settings' health switches in the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED; the Atlas item `c-steps-read`; and choice C of the weigh-in record. A new dependency is the maintainer's decision, made with the pull request that adds it.

This record does not decide what is kept (`2026-12-06-health-what-is-kept`), who sees it (`2026-12-06-health-who-sees`), whether any of it scores (`2026-12-06-health-scoring`), or the step goal (`2026-12-06-steps-goal`), and it does not approve FNS-021.

## Source

FNS-002 (Today's boxes); FNS-004 (the Workout box); Q8 on the Decisions page; `AGENTS.md`; the prototype v254 (`HEALTH_TYPES`, `toggleHealth`, `refreshHealth`, the health bridge note, `openSteps` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; the CARP `health` package's documentation on HealthKit read access (read through Context7 on 2026-12-06). Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.
