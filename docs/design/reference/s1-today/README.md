# Prototype captures for step S1 (Today and the day's reading)

These sixteen pictures show the HTML prototype at 390×844, the size of the Flutter golden images in `mobile/test/features/today/goldens/`. They are for comparing Today and the devotional reading with the prototype by eye.

**They are not part of the 2026-11-10 review.** The review's own reference screenshots are in `docs/reviews/2026-11-10-prototype-to-flutter/reference/` and are dark only. These were captured by Claude on 2026-11-12, so both themes can be compared at the same size and scroll position. Four were added in step S1b, to show the two tags. The last four, of "Write it down" and of the reading after Amen, were captured by Claude on 2026-12-02 for the Architecture Atlas.

| File | What it shows | Flutter golden |
|---|---|---|
| `v254-today-dark.png`, `v254-today-light.png` | Today as it opens | `today_dark.png`, `today_light.png` |
| `v254-today-tasks-dark.png`, `v254-today-tasks-light.png` | Today scrolled to the day's boxes | `today_boxes_dark.png`, `today_boxes_light.png` |
| `v254-today-devo-dark.png`, `v254-today-devo-light.png` | The reading as it opens | `reading_dark.png`, `reading_light.png` |
| `v254-today-devo-end-dark.png`, `v254-today-devo-end-light.png` | The end of the reading, Amen unlocked | `reading_end_dark.png`, `reading_end_light.png` |
| `v254-today-devo-2026-02-07-dark.png`, `v254-today-devo-2026-02-07-light.png` | The reading for February 7: a series line, a headline and the Sent tag | `reading_sent_dark.png`, `reading_sent_light.png` |
| `v254-today-devo-2026-01-03-dark.png`, `v254-today-devo-2026-01-03-light.png` | The reading for January 3: a headline on two lines and the Spirit-led tag | `reading_spirit_dark.png`, `reading_spirit_light.png` |
| `v254-devo-write-dark.png`, `v254-devo-write-light.png` | "Write it down" at the end of the reading, with an answer typed | `write_it_down_dark.png`, `write_it_down_light.png` in `mobile/test/features/journal/goldens/` |
| `v254-devo-done-dark.png`, `v254-devo-done-light.png` | After Amen: the box is checked, and Amen can be undone | none |

## What they are a picture of

- **Prototype file:** `versions/app-v254.html` on branch `app/v241-bold` at commit `3ff4a6f`. That is the layout and navigation baseline of decision Q1. The four pictures of 2026-12-02 were read at commit `04002c7`, the commit pinned in `docs/architecture/explorer/prototype-recipes.json`; the file is the same at both (blob `a0405de`).
- **Runtime:** the repository's local stand-in, `dev/mock-claude.js`, with no saved data: a first-run member called "Dev User".
- **Browser:** headless Google Chrome 157 on Windows 11, one device pixel per point (Chrome 158 for the four pictures of 2026-12-02).
- **Date:** the day the capture ran, Thursday, November 12, with that day's mission line and reading. The Flutter goldens are drawn for the same date. The four pictures of 2026-12-02 show that day's reading, Wednesday, December 2, so their words are not the words in the `write_it_down` golden. The answer typed into "Write it down" is the golden's: "My truck. I think about it more than I pray."
- **The two other dates.** November 12 carries no tag. February 7 and January 3 were captured with the script's `--date` option, which sets the prototype's own test date. The prototype then shows an orange "Test mode" strip where the brand bar is; that strip is the prototype's and is not part of the comparison.

## Where the content differs, and why

The layout is what is being compared. Some of the words differ on purpose:

- **Box titles.** The mock runtime has its own older task list ("Daily Check-In", "Drink 3 Liters of Water"). The app bundles `seed/tasks.json` ("Rally Call", "Hydrate").
- **The reading.** Since step S1b the words are the same: the app bundles v254's readings, with the headline, the tags and the "In Jesus" section. Only the verse differs.
- **The translation.** The prototype shows the verse in the ESV. The app opens it in the BSB, with an ESV tab and a credit line under the verse (decision Q7), so everything below the verse sits lower in the app.
- **The Sent tag in the light theme.** The prototype draws it in the light theme's dark orange. The app draws it in the same bright orange as the Spirit-led tag, which reads better on the dark header (the maintainer's decision of 2026-11-12).
- **Where scripture breaks.** The app's bundled Merriweather draws 2 to 4% wider than the one the prototype loads from Google Fonts, so a verse or a reflection question can break a word earlier. Body text breaks where the prototype's does.
- **Points.** The prototype shows "+2 pts" on each box and a "Week pts" line. The app hides point values unless the preview switch in Settings is on (decision Q5), and shows no total.
- **Left out of S1.** First orders, "Your two" habits, the campaign card, the Stand Firm creed card and "Write it down".

## How to make them again

Each picture has a recipe in `docs/architecture/explorer/prototype-recipes.json`: the tab, what to press and type, where to scroll. `dev/capture_prototype_reference.py` runs them:

```
python3 dev/capture_prototype_reference.py --list
python3 dev/capture_prototype_reference.py --recipes devotional-write,devotional-done
python3 dev/capture_prototype_reference.py --recipes all --out build/prototype-check
```

The twelve older pictures were made with the script's older form, which still works and gives the same file names:

```
python3 dev/capture_prototype_reference.py --out docs/design/reference/s1-today --pages "today,today@#tasks,today+devo,today+devo@end"
python3 dev/capture_prototype_reference.py --out docs/design/reference/s1-today --pages today+devo --date 2026-02-07
python3 dev/capture_prototype_reference.py --out docs/design/reference/s1-today --pages today+devo --date 2026-01-03
```

The script reads the prototype file out of git, so the branch does not need to be checked out. It needs Chrome or Edge, and a network connection for the prototype's web fonts. A recipe with no date of its own, and the older form without `--date`, show the day the script runs: the first command gives November 12's pictures only on a November 12. **The twelve older pictures were not taken again on 2026-12-02.** Their recipes were run into a scratch folder and compared: same screens, same scroll positions, that day's words.

## What they do not show

The mock runtime is not a backend. These pictures are evidence of layout, type and color only, never of data access, sharing, identity or saving.
