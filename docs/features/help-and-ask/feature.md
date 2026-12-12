---
kind: feature-spec
feature_id: FNS-010
status: proposed
risk: low
owner: maintainer
source_ref: claude/contract-help
source_sha: 4f26f6e301be26dc37a7162fbe8d34181a47e719
approved_by: none
test_plan: help sheet widget tests for each built page (opens, reads by screen reader, closes with back and Escape), search tests (a word finds its page, nothing found says so, a destination that is not built is never offered), take me there opens the right page, header button tests on every tab, text scale 1.3 and 390 by 844 golden images in dark and light, the pen opening a new journal entry from each page that draws it, and if a tour is chosen then offered once at the end of setup, not offered again after Finish or Skip, and shown again from Settings
verified_tests: none
implementation_paths: none
verification: none
---

# Help, Ask and the header buttons

**Proposed, not approved, and not built.** Drafted by Claude in the overnight run of 2026-12-05 with prompt P08's method, as the maintainer's decision D4 of that day asks: a proposal whose open questions are decision records. Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-help`: the round search and help buttons in every page's header, the help each page gives, the keyword search the prototype calls Ask, with "take me there", and the tour offered at the end of setup.

## What is already decided

- **Q1** (the [Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): v254 for layout and navigation. The round header buttons are part of that layout, and the shell already draws them (`mobile/lib/src/app/shell_destinations.dart`); all but two do nothing yet.
- **Q5**: show boxes and streak, hide point values until S4. Help text follows it: it states no point value while points are hidden.
- **Q6**: the streak is consecutive days with the devotional done. Help that explains the streak says so.
- **The maintainer's decision of 2026-11-30 (D3):** the prototype shows what the finished app contains; how it behaves is decided only by a record or an approved contract. So the tour and Ask are in the finished app's inventory; whether each is in the first release, and what it does there, is asked below.
- **D3a of 2026-11-30:** Paul and Timothy mentoring, the legacy log, the family report and the junior challenge are archived. Help and search never mention them.

## What a man can do here (proposed)

1. **Find out how a page works from the page itself.** Each built page has a round help button in its header. It opens a short sheet: what the page is for, in one line, and three to six plain steps. It closes with "Got it", with the close button, with Android's back and with Escape, and focus goes back to the button.
2. **Search how the app works.** Whether the round search button is drawn in the first release, and what it does, is open: **BLOCKED** on record `2026-12-05-help-search-button`.
3. **Be shown around once.** Whether the first release offers a tour at the end of setup, and what it shows, is open: **BLOCKED** on record `2026-12-05-help-tour`.
4. **Start a journal entry from any page (proposed).** On Today the pen in the header opens a new journal entry, since S2 ([FNS-003](../private-journal/requirements.md)). This contract proposes the same action on every page that draws the pen, as v254's layout and navigation draw it (Q1); it holds only once the maintainer approves this contract. The entry is the same private journal entry, kept on the phone (Q8), wherever it is started.

## Acceptance and failure cases (proposed)

- The first release ships help for each page that is built when it ships: today Today, the reading, the journal, Train, the workout page and Settings. Each of these draws a help button that opens help written for that page.
- A page whose help is not written does not draw the help button: no help button does nothing. A test checks every tab for this.
- Help describes only what is built in the app it ships with. It never describes a screen, a button or a rule that is planned, archived or only in the prototype.
- Help states no point value while Q5 hides them, and says the streak counts days with the devotional done (Q6).
- The help sheet reads in order with a screen reader, fits at 390 by 844 and at text scale 1.3 without cutting text, and keeps the page under it as it was.
- If the first release has the search on the phone that record `2026-12-05-help-search-button` offers in choices A and C: a typed word that matches a built page lists it with "take me there"; "take me there" opens that page, and the part of it the answer names; nothing found says so in one line; a destination that is not built is never offered; what he types never leaves the phone and is not stored. Anything sent off the phone would be decided on its own.
- Proposed: on every page that draws the pen, tapping it opens a new journal entry, as on Today.
- Failure: help content that cannot be read (a missing or malformed bundled file) shows one line, "Help for this page could not be opened", and the page keeps working.

## What the prototype does that the app should not copy

These are observations of v254 (`versions/app-v254.html` on branch `app/v241-bold`, functions `openHelp`, `HELP`, `openAsk`, `askSearch`, `askGo`, `TOUR`, `drawTour`), not decided behavior.

- Its help text quotes point values throughout ("25 points", "+5"), against Q5; describes Bold Step and the Instagram share, which Q1 leaves out until scoring is decided; describes the Paul and Timothy pages, the family report and the legacy log, which are archived (D3a); and says the streak counts days "with every daily box checked", against Q6.
- Its search sends "take me there" to pages that are archived or not built (the family report, the legacy log, sit out, invite a brother, the campaign).
- Its search footer promises "Coach Gideon answers in his own words", a feature that does not exist.
- Its tour has eight cards, several for tabs the app does not have yet; the 2026-11-10 review already marks the tour text "Do not port" (finding I3).
- Its help reads his own settings (the food mode) into the text.

## Data and privacy

- Help and the tour's text are fixed and bundled with the app. Nothing he does in help is sent or shared.
- A search, if built as the recommended choice, runs on the phone over bundled text: what he types is not stored, not logged and not sent. A search that sent his words anywhere would be a decision of its own (one of the choices in record `2026-12-05-help-search-button`).
- Whether he has seen the tour, if there is one, is one flag on the phone. It is not synced and not shared.
- No group data, no health data, no scoring.

## What it depends on

- **S4a (FNS-005), S4b (FNS-006) and the Board:** nothing. Help and search are local.
- **Content:** help for a page is written when the page is built, in the same pull request ("Docs are part of done" in `AGENTS.md`). Help for Fuel, the Board, Rally, the campaign and challenges waits for those pages.
- **Setup:** the tour, if kept, is offered at the end of setup, which is planned and not built (FNS-007, proposed in pull request #109).

## Open questions

Each is an open decision record, listed on the Decide page. Nothing that depends on one is built before it is answered.

| Question | Record | What waits on it |
|---|---|---|
| What does the search button do in the first release? | `2026-12-05-help-search-button` | Ask and "take me there"; the search button in every header |
| Is there a "Show me around" tour, and what does it show? | `2026-12-05-help-tour` | The tour at the end of setup and its entry in Settings |

## Boundaries and evidence

- Source of the inventory: the Atlas screen `help` and the items blocked by `c-help` in `docs/architecture/explorer/page-flow.json`; the parity row "Help and Ask"; `docs/reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md` ("Proposed `HelpSheet`, `/ask`"; acceptance "Each page's help opens and deep-links").
- Flutter today: `mobile/lib/src/app/shell_destinations.dart` draws search, help, pen, tags and profile on each page; only Today's profile button and the pen do something.
- NOT VERIFIED: nothing here is built or run.

## Tasks (once approved)

1. A help sheet component and its bundled content for the pages that are built: Today, the reading, the journal, Train, the workout page and Settings; widget and golden tests.
2. Wire each page's help button; hide the button on a page with no help yet. Wire the pen on every page that draws it to a new journal entry, with a test per page.
3. The search, as record `2026-12-05-help-search-button` is answered.
4. The tour, as record `2026-12-05-help-tour` is answered, after setup exists.
5. Update the parity row, this contract's status fields and the Atlas items in the same pull request as each step.
