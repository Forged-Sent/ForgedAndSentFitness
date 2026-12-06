# HTML/JavaScript prototype to Flutter behavior contract

The current `index.html` is a large working behavioral prototype, not Flutter source or a trusted backend. Its `window.claude` and `B` adapter cannot be copied as Firebase production authorization. Historical HTML files under `versions/` are snapshots; don't ingest them into agent context by default.

This page is the live record of which prototype screens exist in Flutter. Each pull request that builds or changes a screen updates its row here in the same pull request (Not started, In progress, Implemented).

Use a traceable screen-by-screen migration. Every future vertical slice links the relevant prototype function or UI state at a source SHA, an approved requirement, a Flutter implementation path, positive/negative tests and platform screenshots as appropriate.

**Prototype baseline (decision Q1 on the [Decisions](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page):** v254 for layout and navigation; `main`'s behavior for saves and privacy. Reconcile once and tag it. v254's Bold Step and Instagram actions are left out until scoring is decided in S4. v254 is `versions/app-v254.html` on branch `app/v241-bold` at commit `3ff4a6f`. `main`'s prototype is `index.html` as last changed in commit `dd35157` (v238 plus hardening). The reconciliation and the tag do not exist yet; they are prompt [P02](../reviews/2026-11-10-prototype-to-flutter/prompts/P02-reconcile-prototype-baseline.md).

Detail for every row, with actions, data and acceptance criteria: [screens and UI](../reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md).

| Prototype view | Flutter status | Planned in | Biggest gap to close |
|---|---|---|---|
| App shell: brand bar, hero header, six-tab bar | Implemented | S0 | The round header buttons do nothing yet, except two on Today: the profile button opens Settings, and since S2 the pen opens a new journal entry; three of the six tabs are titled placeholders (Fuel, Board and Rally; since S2 the Walk tab is the private journal, without v254's Brothers and Prayers parts, and Train was built in S3); Rally's own compact header is not built; run on one Android emulator (the S1, S2 and S3 restart tests), not on a phone |
| Legal gate | Not started | Later, not yet scheduled | Prototype stores it in private settings and does not enforce it on writes |
| Setup wizard | Not started | Later, not yet scheduled | Body stats and injuries are sensitive; ADR-0005 defers storing them |
| Today | Implemented | S1 | Shows the date, the streak line, the mission line, the progress ring and the seven daily boxes. Two boxes work: the devotional box, and since S3 the Workout box, which opens Train and checks itself when a workout is finished there. On a day his plan holds no workout (a rest day, before the plan starts, after it ends) the Workout box says so, cannot be tapped and is not counted in the ring (the maintainer, 2026-11-21; not the prototype's rule). The other five are drawn faded and say "Not active yet". Not built: first orders, "Your two" habits, the campaign card, the Stand Firm creed card, the grace and sit-out cards, the Sabbath-only boxes (weigh-in, photos, family report, legacy log) and the mission-complete dialog. Point values are hidden unless the preview switch is on, and no total is shown (decision Q5); the streak counts devotional days, not full days (decision Q6) |
| Devotional | Implemented | S1 | Scroll to the end, Amen, Undo, and the BSB / ESV tab work, and the completion survives a restart. "Write it down" is under Act since S2 and is optional: Amen does not look at it. Not built: the search and help buttons in the page's bar. Since S1b the reading shows v254's words, headline, tags and "In Jesus" section; what still differs is listed below. Two deliberate differences, both the maintainer's of 2026-11-21: the section labels are drawn without the prototype's two slashes, and the ESV notice is Crossway's current wording, longer than the prototype's |
| Journal editor and page | In progress | S2 for writing, listing, editing and deleting; the rest later, not yet scheduled | Built in S2: "Write it down" under the reading, the Journal page (newest first, with the prototype's when-line and 220-character preview), and an entry page to write, change and delete, each with a failed-save state that keeps the text. Entries are private, on the device only and not encrypted (decision Q8). Not built: tags, the Praying for and Answered tabs, search, "On this day", the saved card with its shortcuts, sharing with a Paul, the pen on the four placeholder tabs and on Walk, export, and the Brothers and Prayers parts of the Walk tab (the tab opens on the journal). Adapted, not drift: the editor is a page instead of a dialog; discarding a draft takes a second tap instead of a confirm box; there is no 15-second deadline, because a local save either commits or fails at once. Sign-out does not exist yet, so what happens to the journal at sign-out is still undecided. Golden images are drawn and compared on Windows only. Write, kill, relaunch passed on one Android emulator on 2026-11-19; not run on a phone |
| Train | In progress | S3 for today and the week; the rest later, not yet scheduled | Shows today's card and "Your week", Monday to Sunday, for the Forged program, and a card for a workout begun on an earlier day and not finished. The plan-start dead zone (U1) is closed: a new member has a session on his next lifting day. Not built: the weekly challenge buttons, "New to the gym", "Ready to protect", the calendar strip and other weeks, move day and reset week, own workouts, the alternate-day choice, the volume, steps and weight charts, and the plan form, so every member has the default plan. The rest of Train is a proposed section of FNS-004 with two open records of its own (moving a day, "Ready to protect"); plan setup is FNS-007, proposed in pull request #109 |
| Workout | In progress | S3 for logging; the rest later, not yet scheduled | The prayer gate with "Not now" (Q11), set rows with last time's values, the rest timer, the clock, the finish check and a locked summary work, and survive the app being killed. History is found by movement, not position (U3), and a session can be finished after midnight (U2). Prescriptions show RPE and RIR, which the prototype strips (the maintainer's decision of 2026-11-13). A set with a weight and no reps does not hold Finish up, and the summary says it was not counted (the same day's decision; the prototype holds Finish up for it on a loaded lift). He can add a set to an exercise, up to twelve rows, and remove a set he added while it is empty; a row from the plan is never removed (the maintainer's rules of 2026-11-22, not read from the prototype's own "add set"). The two exercises of a superset are drawn as one group, labelled A1 and A2, from the program's own mark for the day (display only; the maintainer's rule of 2026-11-22). Whether a set needs a weight comes from different places: the app reads a field in `seed/movements.json` (`weightByEquipment`), and the prototype still decides it from the words in the movement's name. Every value in the field is the one the name rule gives, so the two agree until a value is changed; the field is a proposed addition to the contract, and two questions about it are open decision records. Not built: swaps, add exercise, PR points, share to Rally, the workout image, warm-up and cool-down, the coach's guidance, readiness and after-workout ratings, weight advice, lift notes and history, warm-up sets, auto-fill, pause, and unlock to edit; they are a proposed section of FNS-004, "the rest of the workout page", whose questions are open records. Nothing about the body is stored, so volume leaves out body weight. The rest timer's page makes no sound. When a rest reaches zero the phone alerts him with a notification that says only "Rest is over", also when it is locked or he is in another app, if he allows notifications; this is in the contract as a proposed addition. On Android 14 and later the alert is on time once he switches the phone's "Alarms & reminders" on for the app, which a button on the workout page opens (1.0 second after zero on a locked emulator, 2026-11-29); until then it came from 41 seconds to 2 minutes 14 seconds late when the phone had been locked for more than about a minute, and the page says so. Not seen on iOS |
| Exercise detail | Not started | Later, not yet scheduled | In the prototype the video is an outbound link to YouTube; what the app does is an open record. Proposed contract FNS-020 has three open records: which instructions show for his equipment, the video, and whether the guidance speaks as a named coach |
| Weekly challenges | Not started | Later, not yet scheduled | The prototype checks the deadline against the phone's clock. Proposed contract FNS-013 has seven open records, whether video proof is required among them. |
| Fuel | Not started | Later, not yet scheduled | Fasting rule (R3). Proposed contract FNS-011 has six open records. |
| Board | Not started | S4 | R1, R2; client-computed totals |
| Campaign and team | Not started | Later, not yet scheduled | Tab placement differs between forks |
| Rally | Not started | Later, not yet scheduled | Report and block are unreachable in the prototype (U7). Proposed contract FNS-012 has six open records. |
| Profile | Not started | Later, not yet scheduled | Two unrelated PR systems |
| Settings | In progress | S1 for one switch; the rest later, not yet scheduled | Only the preview points switch (decision Q5), a way into the journal (S2), the scripture credits and the way to the build status page exist. Reminders and health are stubs in the prototype; delete is incomplete (U8) |
| Owner tools | Not started | Later, not yet scheduled | Owner gating is hidden-flag only |
| Paul & Timothy | Not started | Later, not yet scheduled | The forks disagree; `main` deferred it for privacy |
| Legacy log, family report, junior challenge | Not started | Later, not yet scheduled | Family report sends personal text to a model without saying so |
| Help and Ask | Not started | Later, not yet scheduled | Proposed contract FNS-010, with two open records (search, tour) |
| Sign-in | Not started | S4 | No implementation plan |

### The reading shows v254's words (step S1b)

The maintainer decided on 2026-11-12 that the readings inside v254 are the real readings for the pilot. Step S1b put them in `seed/devotionals.json` and in the app's copy, for all 366 dates, and the reading now shows the parts it had no data for:

| v254 section | Field | In the app |
|---|---|---|
| Headline under the date ("Every gift came from above") | `headline` | Implemented, on all 366 dates. Its lines are balanced as the prototype's are (`text-wrap: balance`) |
| "In Jesus" section, between Reading and Reflect | `jesus` | Implemented, on all 366 dates |
| "Sent: take it to someone" and "Spirit-led" tags | `sent`, `spirit` | Implemented as words to read, on 48 and 55 dates. They do nothing in v254 either |
| Series line | `series` | Implemented in S1: the 29 February readings |

The prayer, the reflection question and the action are v254's too. What still differs from v254 in the reading:

| Difference | Kind | Why |
|---|---|---|
| The verse opens in the BSB, with a BSB / ESV tab and a credit line under it; v254 shows the ESV only | Design change, decided | Decision Q7 |
| The ESV wording is `seed/esv-verses.json`'s, not v254's own. The two differ on 108 dates, mostly in quotation marks, a first capital or a final full stop | Left as it was | Scripture text is copied only from a named source and has not been checked against a published one. On the work board |
| In the light theme the Sent tag is the bright orange of the Spirit-led tag; v254 draws it in the light theme's dark orange | Design change, decided by the maintainer on 2026-11-12 | The dark orange is hard to read on the dark header (about 3 to 1) |
| A verse or a reflection question can break a word earlier than in v254 | Bundled font file | The bundled Merriweather draws 2 to 4% wider than the one the prototype loads from Google Fonts. Body text (IBM Plex Sans) breaks where v254's does since S1b removed a stray letter spacing. See the [design system page](../design/DESIGN-SYSTEM.md) |
| "Write it down" and the search and help buttons are absent | Not built | S2, and later |

Two box titles on Today differ from v254's reference pictures as well: the app shows `seed/tasks.json`'s Rally Call and Hydrate, and the pictures show Daily Check-In and Drink 3 Liters of Water, which are the titles of the mock runtime the prototype is captured with. That belongs to the prototype reconciliation (prompt P02, on the work board).

These are migration candidates, not a decision to copy every prototype feature or its numeric formulas. Existing details live in `docs/architecture-notes.md`, `seed/` and current `index.html`, with many prior versions preserved.

## Per-feature acceptance contract
1. Record original source commit, explicit source code locations and screenshots/behavior; don't guess functions from an old architecture map.
2. Define a user outcome and failure/offline/accessibility states. Reconcile prototype semantics with accepted ADRs and approved product decisions.
3. Implement using testable Flutter view/view-model/repository boundaries and fakes first.
4. Add unit/widget tests for state, events, error handling, accessibility and meaningful viewport sizes.
5. Run emulator negative authorization tests when data access changes. Verify on Android/iOS first; mark web/desktop gaps precisely.
6. Link PR, test evidence and observed parity in the handoff. Update architecture and status only for implemented behavior.

Do not silently translate unsafe prototype auth, client scoring, private data models or HTML/JS DOM code into Dart.
