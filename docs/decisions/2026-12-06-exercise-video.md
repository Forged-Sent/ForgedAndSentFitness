---
kind: decision
decision_id: 2026-12-06-exercise-video
title: Where does an exercise's video come from, and does it play inside the app?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-020 (exercise detail)
affects: FNS-020
supersedes: none
atlas_item: c-exercise-video
code: Exercise-Q3
---

## Question

`seed/movements.json` gives 217 of the 218 movements a YouTube address, the channel that posted it and its view count; the app bundles that file, and nothing in it is shown yet. The videos belong to their channels, and no licence or permission for any of them is recorded. In the prototype "Watch how to do it" opens YouTube outside the app, naming the channel; when his equipment setup gives the movement another name, it says the video shows the original. The exercise page is the proposed contract FNS-020, and the 2026-11-10 review's acceptance for it is that the muscle map and the cues show with no network. Where does an exercise's video come from, and does it play inside the app?

- **A.** A button that opens the video in YouTube or the browser, naming the channel; nothing plays or is kept in the app. Claude's pick.
- **B.** The video plays inside the exercise page, in the player YouTube offers for other apps.
- **C.** No video in the first release: the page shows the muscles, the cue and the how-to only.
- **D.** Videos made or licensed for the app, kept with it or served by the project.

**Why A:** it gives him the demonstration the program chose, credits the channel that made it, and keeps the app from playing or storing anything it has no licence for.

**A in full.** He sees "Watch how to do it, opens YouTube" with the channel name; a tap leaves the app. It costs a small slice: the button, opening the address, and a test that every address in the bundle is a YouTube address. Later, a video taken down shows YouTube's own notice, and the seed is fixed by hand. Privacy: the app sends nothing about him; the tap opens YouTube, which sees his phone's request as for any link he opens. Licence: linking to a public video is not copying it. No safety or scoring consequence; the movement's own cue and how-to stay on the page.

**Pros of A:** Gives the demonstration the program chose and credits the channel · Nothing played or stored without a licence · Small slice.

**Cons of A:** The tap leaves the app · Removed videos must be fixed in seed by hand.

**B in full.** He sees the video on the page. It costs a medium slice: the player, its terms of use for other apps, what shows with no network, and tests. Later, the app depends on YouTube's player and its terms. Privacy: the player loads YouTube's code inside the app and YouTube can tell what he watches; the app's privacy page has to say so. Licence: embedding is governed by YouTube's terms and each channel's choice to allow it. No safety or scoring consequence.

**Pros of B:** Plays on the page.

**Cons of B:** Medium slice tied to YouTube's player and terms · YouTube can tell what he watches inside the app.

**C in full.** He sees the text only. It costs nothing more than the page. Later, a video can be added by A, B or D. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing more.

**Cons of C:** Text only.

**D in full.** He sees a video made for the app, also with no network if it is kept with the app. It costs much more: filming or licensing 218 movements, storage, and a large app or a server. Later, the videos the project films are its own, and licensed ones are used on the licence's terms, which can end; bundled videos make the app larger with every movement, and served ones need a server and its upkeep. Privacy: none if kept with the app; served from the project, the phone asks the project's server for each video, which then sees his phone's address and what he watched, and the privacy page says so. Licence: as filmed or as licensed. No scoring consequence.

**Pros of D:** Videos the project controls; can work offline.

**Cons of D:** Costs much more: 218 movements filmed or licensed · A large app or a server to run.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Video" item of the exercise page in the proposed contract FNS-020 (`docs/features/exercise-detail/feature.md`), which marks it BLOCKED, and the Atlas item `c-exercise-video`.

This record does not decide the muscles figure (whose origin FNS-020 asks to be recorded), the cue and how-to text (the seed, with five movements whose instructions disagree on the work board), or the coach's voice (record `2026-12-06-workout-coach-voice`), and it does not approve FNS-020.

## Source

`seed/movements.json` (`video`: `url`, `channel`, `views`); the 2026-11-10 review (`06-SCREENS-AND-UI.md`, Exercise detail: "Video is an outbound link"; acceptance "Muscle map and cues render offline"); the prototype v254 (`drawVideoPage`, `openVideo` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.
