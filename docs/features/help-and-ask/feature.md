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
verified_tests: mobile/test/features/help/search_status_test.dart, mobile/test/features/help/help_search_test.dart, mobile/test/features/help/help_search_page_test.dart, mobile/test/features/help/help_search_routing_test.dart
implementation_paths: mobile/lib/src/features/help, mobile/lib/src/features/help/presentation/help_search_page.dart, mobile/lib/src/app/help_search_launcher.dart, mobile/lib/src/app/forged_sent_app.dart, mobile/lib/src/design/fs_hero_header.dart, mobile/lib/src/features/settings/presentation/settings_page.dart
verification: Windows Flutter rule and widget tests cover search, navigation, and scrolling the search header and results at 320 by 568 with 3.12 text scale and a simulated 300-point keyboard inset. Phone runs and real screen readers remain unverified.
---

# Help, Ask and the header buttons

**FNS-010 is proposed.** The maintainer decided [Help-Q1 A](../../decisions/2026-12-05-help-search-button.md) on 2026-12-26. That decision covers the local search described below. It leaves the rest of this contract proposed.

This contract covers the Atlas item `c-help`: the round search and help buttons in every page's header, the help each page gives, the keyword search the prototype calls Ask, with "take me there", and the tour offered at the end of setup.

## What is already decided

- **Q1** (the [Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): v254 for layout and navigation. The round header buttons are part of that layout, and the shell already draws them (`mobile/lib/src/app/shell_destinations.dart`); the search button opens local help. Today’s profile and pen shortcuts keep their existing actions.
- **Q5**: show boxes and streak, hide point values until S4. Help text follows it: it states no point value while points are hidden.
- **Q6**: the streak is consecutive days with the devotional done. Help that explains the streak says so.
- **The maintainer's decision of 2026-11-30 (D3):** the prototype shows what the finished app contains; how it behaves is decided only by a record or an approved contract. So the tour and Ask are in the finished app's inventory; whether each is in the first release, and what it does there, is asked below.
- **D3a of 2026-11-30:** Paul and Timothy mentoring, the legacy log, the family report and the junior challenge are archived. Help and search never mention them.

## What a man can do here (proposed)

1. **Find out how a page works from the page itself.** Each built page has a round help button in its header. It opens a short sheet: what the page is for, in one line, and three to six plain steps. It closes with "Got it", with the close button, with Android's back and with Escape, and focus goes back to the button.
2. **Search how the app works.** Built under Help-Q1 A. Tap the search button in a page header, then type a few words or choose a suggestion. Up to six answers from the bundled help appear. Before typing or after a miss, choose Browse topics to find a title by section. Selecting one displays its answer. Typing again searches normally, and Clear resets the search. “Take me there” reveals the named page or section. Search for dark mode, light mode or matching the phone to reach Appearance in Settings. Search for preview points to reach Points. The Settings header opens the same search. Opening an answer never changes either setting. If the tab holds another page, it returns to that page and explains how to continue. This preserves a journal draft or an active workout.
3. **Be shown around once.** Whether the first release offers a tour at the end of setup, and what it shows, is open: **BLOCKED** on record `2026-12-05-help-tour`.
4. **Start a journal entry from any page (proposed).** On Today the pen in the header opens a new journal entry, since S2 ([FNS-003](../private-journal/requirements.md)). This contract proposes the same action on every page that draws the pen, as v254's layout and navigation draw it (Q1); it holds only once the maintainer approves this contract. The entry is the same private journal entry, kept on the phone (Q8), wherever it is started.

## Acceptance and failure cases (proposed)

- The first release ships help for each page that is built when it ships: today Today, the reading, the journal, Train, the workout page and Settings. Each of these draws a help button that opens help written for that page.
- A page whose help is not written does not draw the help button: no help button does nothing. A test checks every tab for this.
- Help describes only what is built in the app it ships with. It never describes a screen, a button or a rule that is planned, archived or only in the prototype.
- Help states no point value while Q5 hides them, and says the streak counts days with the devotional done (Q6).
- The help sheet reads in order with a screen reader, fits at 390 by 844 and at text scale 1.3 without cutting text, and keeps the page under it as it was.
- A search such as “rest timer” offers Train. Each result names a destination in this build. A search without a match explains what happened. Close or Back leaves the current page as it was. Reopening search starts with an empty field. A tab with an unfinished entry keeps the original text and navigation history.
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
- Search uses only the bundled catalog. Queries live in the open field. The app never stores, transmits or logs them and requests that the keyboard disable suggestions and personalized learning. The navigation layer receives a destination identifier only.
- Whether he has seen the tour, if there is one, is one flag on the phone. It is not synced and not shared.
- No group data, no health data, no scoring.

## What it depends on

- **S4a (FNS-005), S4b (FNS-006) and the Board:** nothing. Help and search are local.
- **Content:** help for a page is written when the page is built, in the same pull request ("Docs are part of done" in `AGENTS.md`). Help for Fuel, the Board, Rally, the campaign and challenges waits for those pages.
- **Setup:** the tour, if kept, is offered at the end of setup, which is planned and not built (FNS-007, proposed in pull request #109).

## Decision records

The tour still needs a decision. Search is independent of the tour.

| Question | Record | What waits on it |
|---|---|---|
| Search | [Help-Q1 A](../../decisions/2026-12-05-help-search-button.md) | Decided and implemented separately |
| Is there a "Show me around" tour, and what does it show? | `2026-12-05-help-tour` | The tour at the end of setup and its entry in Settings |

## Boundaries and evidence

- Source of the inventory: the Atlas screen `help` and the items blocked by `c-help` in `docs/architecture/explorer/page-flow.json`; the parity row "Help and Ask"; `docs/reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md` ("Proposed `HelpSheet`, `/ask`"; acceptance "Each page's help opens and deep-links").
- The header delegates search to `mobile/lib/src/app/help_search_launcher.dart`. The plain-language catalog and matching rules are in `mobile/lib/src/features/help/domain/`. The tests in `mobile/test/features/help/` exercise ranking, navigation, screen reader labels and preservation of unsaved drafts.
- The Windows tests exercise the real routes and preserve open drafts. Android and iOS device behavior and spoken output remain **NOT VERIFIED**.

## Tasks and scope

1. A help sheet component and its bundled content for the pages that are built: Today, the reading, the journal, Train, the workout page and Settings; widget and golden tests.
2. Wire each page's help button; hide the button on a page with no help yet. Wire the pen on every page that draws it to a new journal entry, with a test per page.
3. The local search and destination buttons are implemented under [Help-Q1 A](../../decisions/2026-12-05-help-search-button.md).
4. The tour, as record `2026-12-05-help-tour` is answered, after setup exists.
5. Update the parity row, this contract's status fields and the Atlas items in the same pull request as each step.
