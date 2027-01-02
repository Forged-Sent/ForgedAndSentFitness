---
kind: feature-spec
feature_id: FNS-020
status: proposed
risk: medium
owner: maintainer
source_ref: claude/contract-workout-area
source_sha: c41f76bf58667cdd192d6ed76d9919624f31e3a6
approved_by: none
test_plan: the page for every movement and equipment setup in the bundled library with no network, the instructions shown only as the setup record says, the movements the work board lists as disagreeing with themselves shown without their steps, a movement that is not in the library, the cue and how-to split into their parts, the video as its record says, opening the page makes no network request and only a tap on the video does, ways in from the workout page and the warm-up list, a screen reader and text scale 1.3, golden images at 390x844 in dark and light, a test that the page writes nothing
verified_tests: none
implementation_paths: none
verification: none
---

# Exercise detail: how to do a movement

**Proposed, not approved, and not built.** Drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as the maintainer's decision D4 of 2026-12-05 asks for the areas of the app that had no contract: a proposal whose open questions are decision records. Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-exercise` and the planned screen `exercise`: the page a man opens to see how to do a movement. It was written with the rest of the workout page and the rest of Train, which are proposed sections of [FNS-004](../workout-logging/feature.md), in the same pull request.

## Why a contract of its own, and not a section of FNS-004

- **It reads the movement library and writes nothing.** None of FNS-004's rules on sessions, sets, finishing and storage apply to it.
- **It is opened from more than one place:** a lift on the workout page, the day's warm-up list, and, if their records choose them, the swap list and the add-exercise list. It is the library's page, not the workout's.
- **Its open questions are about content and its licence** (videos made by others, a drawn figure, a verse), which is a different review from logging sets.
- **It has a route of its own,** proposed in the 2026-11-10 review as `/train/exercise/:id`.

## User outcome

A man who does not know a movement, or wants to check his form, opens it and sees what it works, a cue, the steps to do it and a demonstration. All of it but the video is there in a gym with no signal.

## What is already decided

- **L11** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): `seed/` is the one source of the program's content. The app's `mobile/assets/content/movements.json` is a byte-for-byte copy of `seed/movements.json`, which holds for each of the 218 movements its pattern, the muscles it works, a cue, a how-to, its name for each equipment setup and, for 217 of them, a YouTube address and its channel.
- **FNS-004** (approved): a movement is shown by its name for his equipment setup.
- **Q7**, as a whole: every verse is bundled in BSB, which is the default; ESV is the alternate, within the 499-verse limit and Crossway's other conditions and with its notice, and the maintainer confirms with Crossway before public release.
- **The maintainer's decision of 2026-11-30 (D3):** the prototype shows what the finished app contains; how it behaves is decided only by a record or an approved contract.

## Acceptance and failure cases (proposed)

1. **Ways in.** A lift's name, or its small picture, on the workout page, before the start, while he logs and in the summary; each movement of the day's warm-up list (proposed in FNS-004's section "the rest of the workout page"); and, proposed here, each movement's name in the swap list and the add-exercise list, if records `2026-12-06-workout-swaps` and `2026-12-06-workout-add-exercise-and-own-workouts` build those lists. Back returns him where he was. What he typed and was stored is there, since the workout page saves as he types; a change that had failed to save is forgotten when he leaves the page, as FNS-004 was approved. Opened from a workout, the page is given the movement and the name that workout shows for it, and goes by that, not by his equipment setup today: a workout logged before he changed his setup opens the version he did. Where the page cannot tell which version that was, it withholds the steps, as for a version without its own, with a planned test that opens a finished workout after a change of setup.
2. **The head of the page.** The movement's name for his equipment setup; under it its pattern and the muscles it works, as text from the seed.
3. **Muscles.** As text, always. Whether a front-and-back figure with the worked muscles filled in is shown too, as the prototype draws one in its own code with outlines whose origin is not recorded: **BLOCKED** on record `2026-12-06-exercise-muscle-figure`.
4. **Video.** Where it comes from and whether it plays in the app: **BLOCKED** on record `2026-12-06-exercise-video`.
5. **How to do it.** The cue and the how-to from the seed, the how-to split into its own labelled parts ("Setup", "Move", "Watch for", "Tip" and the others it uses). The seed has one cue and one how-to per movement, while his equipment setup can make it a different exercise (Pull-Up is a Barbell Underhand Bent-Over Row in a home gym): which instructions the page shows for his version is **BLOCKED** on record `2026-12-06-exercise-instructions-for-his-setup`. The maintainer chose Coach Gideon with his badge and Judges 6:12 ([record](../../decisions/2026-12-06-workout-coach-voice.md), B). The badge's origin and licence must be recorded first. The verse follows Q7, with BSB as default and ESV as the alternate subject to its limits and conditions and Crossway's notice. The app has no coach or clinician watching him. Proposed in every case: a movement whose instructions the work board lists as disagreeing with themselves (Medicine Ball Slam, Pause Deadlift, Pause Squat, Shuttle Run) is shown with its name and muscles and without its cue and steps, with one line that they are being checked, until its row is done.
6. **No network.** Everything but the video shows with no network, as the 2026-11-10 review's acceptance asks ("Muscle map and cues render offline", for the cues; the figure as item 3 says).
7. **A movement that is not in the library** (an old link, or a movement removed from the seed): "This movement is not in the library." and Back.
8. **Accessibility.** Each part has a heading a screen reader announces; the video, if any, is a button with a name that says where it goes; nothing overflows at text scale 1.3 on a 320 by 568 screen.

**Out of scope:** browsing or searching the library on its own; a man's own notes or history for the movement, which are the workout page's (FNS-004's proposed section and record `2026-12-06-workout-lift-notes`).

## Privacy and data

The page reads bundled content and nothing of his, and stores nothing. Opening it makes no network request. Only a tap on the video does, and only as record `2026-12-06-exercise-video` decides: under A the tap leaves the app for YouTube; under B YouTube's player loads in the page after the tap, and the app's privacy page says what YouTube can see; under D the video is kept with the app and nothing is sent, or is fetched from where the project keeps it, which sees his phone's address and what he watched. Nothing about him is ever put in the request. No body data, no score.

## Boundaries and evidence

- **Prototype:** `drawVideoPage`, `openVideo`, `MUSCLE_MAP` and `howToParts` in `versions/app-v254.html` on branch `app/v241-bold` (decision Q1), described here and not decided.
- **Content:** `seed/movements.json`; its copy `mobile/assets/content/movements.json`.
- **Review:** `docs/reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md`, Exercise detail: the proposed route `/train/exercise/:id`, the gap "Video is an outbound link", and the acceptance "Muscle map and cues render offline".
- **The Atlas:** the screen `exercise` and the blocker `c-exercise` in `docs/architecture/explorer/page-flow.json`; the parity row "Exercise detail" in `docs/knowledge/PROTOTYPE-PARITY.md`.
- **Open questions:** records `2026-12-06-exercise-video`, `2026-12-06-exercise-instructions-for-his-setup` and `2026-12-06-exercise-muscle-figure`. The coach's voice is decided by `2026-12-06-workout-coach-voice`, B.
- **Related rows on the work board:** "Movements have stable ids" (a movement's id is still its name in the seed, so a link to the page is a name); the rows on Medicine Ball Slam, Pause Deadlift, Pause Squat and Shuttle Run, whose instructions disagree with themselves; and "Dumbbells Only" names that need a bar.
- **NOT VERIFIED:** nothing here is built or run.

## Tasks

1. Maintainer: answer the three open records, then approve this contract or change it.
2. The page and its route, reading the bundled library: widget tests with no network, with a screen reader and at text scale 1.3; golden images in dark and light; a test that it writes nothing and that opening it makes no network request.
3. The instructions for each equipment setup as record `2026-12-06-exercise-instructions-for-his-setup` says, with any seed change it needs.
4. The video, as record `2026-12-06-exercise-video` says.
5. The ways in from the workout page and the warm-up list; from the swap and add-exercise lists if their records choose them.
6. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.
