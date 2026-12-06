# Prototype captures for the Architecture Atlas (screens with no step folder of their own)

These twenty-five pictures show the HTML prototype at 390×844, the size of the Flutter golden images. Each one is the prototype picture of a screen in the Architecture Atlas's page flow. They are here so that the maintainer and a colleague can pick a screen in the Atlas and see what the prototype does there.

**They are not part of the 2026-11-10 review**, and they are not a step's parity record. They were captured by Claude on 2026-12-02. The screens of steps S0, S1 and S3 have their pictures in `s0-shell/`, `s1-today/` and `s3-train-workout/`.

**Dark only.** A folder gets light pictures when a step compares both themes with golden images. No step has done that for these screens.

| File | What it shows | Atlas screen / state or view | Recipe | Date shown | Flutter golden |
|---|---|---|---|---|---|
| `v254-settings-dark.png` | Settings, reached from the profile page | settings | `settings` | 2026-12-02 | none |
| `v254-exercise-dark.png` | A movement's page: muscles, video and coaching | exercise | `exercise` | 2026-11-09 | none |
| `v254-challenge-dark.png` | A weekly challenge's page | challenges | `challenges` | 2026-11-09 | none |
| `v254-challenge-buttons-dark.png` | The challenge buttons on Train | challenges / on-train | `challenges-buttons` | 2026-11-09 | none |
| `v254-fuel-dark.png` | Fuel as it opens | fuel | `fuel` | 2026-12-02 | none |
| `v254-fuel-meals-dark.png` | Fuel scrolled to the meals, Breakfast open | fuel / meals | `fuel-meals` | 2026-12-02 | none |
| `v254-fuel-ideas-dark.png` | Meal ideas | fuel / meal-ideas | `fuel-ideas` | 2026-12-02 | none |
| `v254-journal-empty-dark.png` | The journal with nothing written yet | journal / nothing-written | `journal` | 2026-12-02 | `journal_empty_dark.png` |
| `v254-journal-entries-dark.png` | The journal with one entry | journal / entries | `journal-entries` | 2026-12-02 | `journal_dark.png` |
| `v254-journal-new-dark.png` | A new entry | journal-entry / new-or-change | `journal-entry` | 2026-12-02 | none |
| `v254-journal-opened-dark.png` | An entry opened from the journal | journal-entry / opened | `journal-entry-open` | 2026-12-02 | `journal_entry_dark.png` |
| `v254-brothers-dark.png` | Walk, on Brothers | brothers | `brothers` | 2026-12-02 | none |
| `v254-prayers-dark.png` | Walk, on Prayers | prayers | `prayers` | 2026-12-02 | none |
| `v254-board-dark.png` | The Board as it opens | board | `board` | 2026-12-02 | none |
| `v254-board-points-dark.png` | "How points work" | board / how-points-work | `board-points` | 2026-12-02 | none |
| `v254-campaign-dark.png` | The campaign page | team | `team` | 2026-12-02 | none |
| `v254-rally-dark.png` | Rally as it opens | rally | `rally` | 2026-12-02 | none |
| `v254-legal-gate-dark.png` | The agreement a new man sees first | legal | `legal` | 2026-12-02 | none |
| `v254-legal-documents-dark.png` | The legal documents, in Settings | legal / documents | `legal-documents` | 2026-12-02 | none |
| `v254-legal-terms-dark.png` | The Terms of Use, opened | legal / terms | `legal-terms` | 2026-12-02 | none |
| `v254-setup-dark.png` | The setup wizard's first step | setup | `setup` | 2026-12-02 | none |
| `v254-profile-dark.png` | His profile | profile | `profile` | 2026-12-02 | none |
| `v254-help-dark.png` | "How this page works", on Today | help | `help` | 2026-12-02 | none |
| `v254-ask-dark.png` | Ask | help / ask | `help-ask` | 2026-12-02 | none |
| `v254-owner-tools-dark.png` | Owner tools, reached from Settings | owner-tools | `owner-tools` | 2026-12-02 | none |

The golden images are in `mobile/test/features/journal/goldens/`.

## What they are a picture of

- **Prototype file:** `versions/app-v254.html` at commit `04002c7564aef137155207497517f72fe8b3f114`, the tip of branch `app/v241-bold` on 2026-12-02. That is the layout and navigation baseline of decision Q1. The commit is pinned in one place, `docs/architecture/explorer/prototype-recipes.json`, and nothing reads the branch name. The file is the same one the older pictures cite at commit `3ff4a6f` (blob `a0405de`).
- **Runtime:** the repository's local stand-in, `dev/mock-claude.js`, with no saved data: a first-run member called "Dev User". The stand-in says he owns the group, which is why Owner tools can be reached.
- **Browser:** headless Google Chrome 158 on Windows 11, one device pixel per point.
- **Date:** the day the capture ran, Wednesday, December 2, 2026, with that day's words, except the three pictures marked 2026-11-09. Those use the prototype's own test date to reach a Monday, when the default plan has a workout and the week's challenges show. The prototype then shows an orange "Test mode" strip where the brand bar is; the strip is the prototype's.
- **What was typed:** the journal pictures with an entry have one made-up entry, "Squatted 5 by 135 and it moved well. Thank you, Lord." Nothing else was typed.
- **How each was reached:** by its recipe: the tab, then what to press, then where to scroll. Each recipe also says what must be on the screen when it is done, and the capture keeps no picture for a recipe that did not get there.

## Where the content differs from the app, and why

Most of these screens are not built in the Flutter app, so there is nothing to compare yet. The Atlas says which.

For the journal, which is built:

- **Where it lives.** In the prototype the journal is one of three parts of the Walk tab, beside Brothers and Prayers. In the app the Walk tab opens on the journal, and Brothers and Prayers are not built.
- **An entry is a dialog in the prototype and a page in the app.** The prototype's dialog also has a row of tags. The app's page has "Save changes", "Close" and "Delete this entry".
- **The words.** The golden images were drawn with their own entry and question. The entry here is the made-up one above.

These pictures were paired with the golden images by what they show, for the Atlas. Nobody has compared them line by line; that is a step's parity work.

## Screens with no picture here

Five Atlas screens have no prototype picture, and the Atlas says why on each: App start (v254's loading screen leaves by itself and a recipe cannot hold it), Build status (new in the Flutter app), Check-in and pain, Sign-in, and Sign-in and security (each comes from a contract; v254 has no such page). The reasons are in the `without` list of the recipe file.

## How to make them again

```
python3 dev/capture_prototype_reference.py --list
python3 dev/capture_prototype_reference.py --recipes fuel,board
python3 dev/capture_prototype_reference.py --recipes all --out build/prototype-check
```

The first lists every recipe and its files. The second takes those two again, in place, and sets their "Date shown" in the recipe file to the day it ran: change the table above to match. The third takes every picture into another folder and touches nothing here, which is how to check that every recipe still lands.

The script reads the prototype file out of git at the pinned commit, so the branch does not need to be checked out. It needs Chrome or Edge, and a network connection for the prototype's web fonts.

To add a picture, see "Prototype pictures" in `docs/architecture/explorer/README.md`.

## What they do not show

The mock runtime is not a backend. These pictures are evidence of layout, type and color only, never of data access, sharing, identity or saving.
