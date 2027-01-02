# Design system

**Status: the foundation and the components Today needs are implemented; the rest are still planned.** Build step S0 put the colors, type, spacing, the shell and four components under `mobile/lib/src/design/`. Build step S1 added the progress panel's colors, the reading's type styles and the components Today and the reading are built from. Every row below says which it is. Each later step that builds a planned component changes its row here in the same pull request.

The values were read from the prototype as it renders, not from its stylesheet by eye: `versions/app-v254.html` on branch `app/v241-bold` at `3ff4a6f` (decision Q1), rendered at 390×844 and inspected in both themes. The theme rules, the font list and the hero photograph are identical in `index.html` on `main`. Where this page and the prototype disagreed, the prototype won.

Reference pictures: the [review's screenshots](../reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md) (dark only), the [S0 captures](reference/s0-shell/README.md) of v254's shell and the [S1 captures](reference/s1-today/README.md) of v254's Today and reading, each in dark and light.

## Colors that change with the theme

Implemented in `mobile/lib/src/design/fs_colors.dart` (`FsColors.dark`, `FsColors.light`) and written out as two explicit color schemes in `fs_theme.dart`. Nothing is derived from a seed color.

| Token | In code | Dark | Light |
|---|---|---|---|
| Background | `background` | `#151719` | `#f3f0eb` |
| Surface / raised surface | `surface` / `surfaceRaised` | `#222528` / `#303337` | `#ffffff` / `#e4dfd8` |
| Text / muted text | `text` / `textMuted` | `#f2f0eb` / `#b6b3ae` | `#292521` / `#68615b` |
| Hairline | `hairline` | `#414448` | `#d1c9c0` |
| Accent / text on accent | `accent` / `onAccent` | `#f17b32` / `#171411` | `#ae4514` / `#ffffff` |
| Highlight ("brass") | `highlight` | `#ff9a55` | `#9d3e13` |
| Danger | `danger` | `#f08076` | `#a4281c` |

## Colors that are the same in both themes

The brand bar, the hero header and the tab bar are dark on a light page too, and the primary button keeps one orange. These were missing from this page before S0. Implemented as constants on `FsColors`.

| Token | In code | Value | Used for |
|---|---|---|---|
| Night | `night` | `#101214` | Brand bar and tab bar background |
| Brand bar rule | `brandBarRule` | `#333333` | Line under the brand bar |
| Tab bar rule | `tabBarRule` | `#383a3c` | Line above the tab bar |
| Brand mark | `brandMark` | `#f17b32` | The shield in the brand bar |
| Gold | `gold` | `#e87328` | Primary button, the rule under the hero, the profile button's ring |
| Text on gold | `onGold` | `#151719` | Primary button label |
| Hero ink | `heroInk` | `#f5f1eb` | Hero title; "Forged & Sent" in the brand bar |
| Hero subtle | `heroSubtle` | `#e3ddd4` | The line under the hero title |
| Hero kicker | `heroKicker` | `#f4aa76` | The small caps line above the hero title |
| Hero button ring / ink | `heroButtonRing` / `heroButtonInk` | `#d0c2a0` / `#efe4c8` | The round hero buttons |
| Hero scrim | `heroScrimStart` → `heroScrimEnd` | `#0c0d0e` at 92% → 48% | Dark wash over the photograph, left to right |
| Hero ridges | `heroRidgeFar` / `heroRidgeNear` | `#2a241b` / `#14120e` | The two drawn ridges along the bottom of the hero |
| Tab inactive / active | `tabInactive` / `tabActive` | `#aaa9a5` / `#ff8840` | Tab icons, labels and the bar above the current tab |
| Panel | `panel` | `#1c1f21` | The progress panel under Today's header (added in S1) |
| Ring track / ring value | `ringTrack` / `ringValue` | `#3a3326` / `#ff974c` | The progress ring's unfilled and filled parts; the numbers beside it (added in S1). `ringValue` is the prototype's `--gold-2`, and since S1b also the color of the Spirit-led tag |

**Changed in S0, because the prototype differs from what this page said:**

- **Primary button:** `#e87328` with `#151719` text in both themes. This page implied the accent and text-on-accent pair, which would have made it `#ae4514` with white text in light.
- **Journal button ring:** the highlight color of the theme (`#ff9a55` dark, `#9d3e13` light), with the glyph in the accent color.
- **Profile button:** raised surface of the theme with a gold ring.

## Spacing, radius and sizes

Implemented in `mobile/lib/src/design/fs_tokens.dart`.

| Token | Value |
|---|---|
| Page margin (`FsSpacing.page`) | 16 |
| Space between blocks (`FsSpacing.block`) | 22 |
| Space under the last block (`FsSpacing.pageBottom`) | 28 |
| Card padding (`FsSpacing.card`) | 14 |
| Hero padding (`heroTop`, `heroBottom`) and line gap (`heroGap`) | 18, 20 and 10 |
| Radius (`FsRadius`) | 8 base (buttons); 10 cards; 12 large cards and dialogs; full round for icon buttons |
| Brand bar / tab bar height (`FsSizes`) | 34 / 60, before the status-bar and home-indicator insets |
| Bar above the current tab | 3 |
| Button height | 48; mini 40 |

## Type

Implemented in `mobile/lib/src/design/fs_typography.dart` (`FsFonts`, `FsText`).

| Role | Typeface | Style in code |
|---|---|---|
| Headings and labels (uppercase, tracked) | Saira Condensed 500–800 | `heroTitleLarge` 38/800, `heroTitle` 32/800, `heroSubtitle` 16.5/600, `kicker` 12.5/600, `labelCaps` 14/600, `button` 14/700, `buttonMini` 12.5/600, `tabLabel` 10.5/600, `brandBar` 12.5/700. Added in S1: `ringValue` 24/800, `ringLabel` 10/700, `stat` 12/600, `tally` 24.5/700, `boxCommand` 10.5/700, `boxPoints` 14/700, `sectionLabel` 13/600, `readingSeries` 13/700. Added in S1b: `readingHeadline` 22/700 (the headline under a reading's date), `tag` 12/700 (the words in a tag pill) |
| Body | IBM Plex Sans 400–600 | `body` 14, `bodySmall` 12.5, `sectionTitle` 15/600. Added in S1: `boxTitle` 15/700 |
| Scripture | Merriweather italic | `scripture` 15. Added in S1: `scriptureLarge` 16.5 (the verse of a reading), `scriptureSmall` 14 (its reflection question), `readingTitle` 26 (the date above a reading) |
| Wordmark on the opening screen | Saira Stencil One | `wordmark`; bundled, not used by any screen yet |

**Changed in S0:** the brand bar's "Forged & Sent" is Saira Condensed 700, as in the prototype. This page gave Saira Stencil One as the brand wordmark; the prototype uses the stencil face only on its opening screen.

**Changed in S1b: every style states its tracking.** Ten styles had no letter spacing of their own, because the prototype has none there: `body`, `bodySmall`, `sectionTitle`, `boxTitle`, `scripture`, `scriptureLarge`, `scriptureSmall`, `ringValue`, `tally` and `avatar`. A Flutter style that leaves it out takes it from the text style around it, and Material's default for body text is a quarter of a point between letters. So body text and scripture ran wider than the prototype's and lines broke a word earlier. Each of the ten now says `letterSpacing: 0`. Measured on 2026-11-12 for one 53-character line of body text at 14 points: 356.35 in Chrome, 369.59 in the app before, 356.34 after. All 14 golden images changed and were redrawn.

**Merriweather still runs wider than the prototype's, and that is the bundled font file.** With the stray spacing gone, the same words in Merriweather italic are still 2 to 4% wider in the app than in Chrome (one reflection question at 14 points: 288.70 in Chrome, 298.10 in the app). The prototype loads Merriweather from Google Fonts; the app bundles the last static release, as said below. So a verse or a reflection question can still break a word earlier than in v254. Left as it is. IBM Plex Sans matches Chrome to a hundredth of a point at 14 points and to a tenth at 12.5.

**Added in S1:** the date above a reading. The prototype asks for bold upright Merriweather, which it does not load, so the browser draws the bundled italic and thickens it. `readingTitle` does the same: Merriweather italic at weight 800, thickened by the text engine. No upright or bold Merriweather file is bundled.

**Added in S3:** the text roles of Train, the workout page and dialogs, in `mobile/lib/src/design/fs_typography_workout.dart` (`FsWorkoutText`), read from v254's stylesheet. Each is one of the `FsText` roles with another size or weight, and none names a letter spacing of its own, so tracking is decided in one file only.

| Role | Starts from | Size and weight |
|---|---|---|
| `dialogTitle`, `dialogBody` | `labelCaps`, `body` | 17/700, 14.5 |
| `prayer`, `prayerAmen` | `body`, `labelCaps` | 15.5, 15.5/700 |
| `status`, `meta` | `labelCaps` | 14.5, 13 |
| `pageTitle` (a workout's title on its own page) | `heroTitle` | 26 |
| `rowTitle`, `weekTitle`, `weekSubtitle`, `rowMark` | `readingSeries`, `body` | 15.5/600, 14/600, 13, 19 |
| `weekday`, `weekdayNumber` | `stat`, `labelCaps` | 12/500, 16.5 |
| `exerciseName`, `prescription` | `readingSeries`, `body` | 14.5/600, 14/600 |
| `setLabel`, `setPrevious`, `fieldValue`, `fieldTag` | `buttonMini`, `bodySmall`, `body` | 12.5, 11/500, 16/500, 12 |
| `clock`, `restTime`, `statValue` (tabular figures) | `tally` | 26, 19, 19 |
| `statLabel`, `summaryHead`, `summaryName`, `summaryLabel`, `summaryValue` | `stat`, `sectionLabel`, `readingSeries`, `body` | 11, 13/700, 15, 12, 14/500 |

They are in a file of their own because another branch was changing `fs_typography.dart` at the same time; folding them into `FsText` is on the work board.

All four families are bundled as assets under `mobile/assets/fonts/`. Nothing is fetched at runtime. Every family is under the SIL Open Font License 1.1, and its `OFL.txt` is bundled beside it. Source commits and SHA-256 values: `mobile/assets/SOURCES.md`. Merriweather and IBM Plex Sans are the last static releases, not the current variable ones; Merriweather's current file is over the repository's 2 MB limit for a binary asset.

CSS `text-transform: uppercase` has no Flutter equivalent. Widgets that use a caps style uppercase their own text and give screen readers the text as written.

## Hero photograph

`mobile/assets/images/hero_mountain.jpg`, with a 2.0x variant. It is the prototype's `--mtn-photo`, 750×1333, unchanged at 2.0x and scaled down for 1x. There is no 3.0x: the source is too small. **Its origin and licence are not recorded anywhere in this repository.** The photograph is already public: this repository is public, and the photo has been on `main` inside the prototype since v145 (`275fce2`). Settling this is the maintainer's, and it matters now, not only before the app is distributed (see the board).

## Conventions

Other measurable conventions: tap targets mostly 44–52 px; body text mostly 12–15 px; `safe-area-inset` used 32 times; reduced-motion handled; breakpoints only below 430 px (phone-only layout); Dark, Light and Auto themes.

In Flutter so far: the app follows the phone's dark or light setting until he chooses Dark, Light or Follow the phone in Settings (decided 2026-12-26, record `2026-12-06-settings-appearance`, B); text follows the phone's text size, and the shell, Today, the reading and Settings are tested without overflow at 1.3× and 2×; the brand bar and tab bar cover the status-bar and home-indicator insets, and because the brand bar is dark in both themes the shell asks the phone to draw its status bar (the clock, the signal, the battery) light in both. A box that cannot be used yet is drawn at half opacity, offers no tap, and is announced to a screen reader as not available.

**At the largest text sizes** (the maintainer's decision Workout-Q21 of 2026-12-10, record `2026-12-09-text-that-does-not-fit-at-the-largest-sizes`). An iPhone's largest Larger Text size is 3.12×, beyond the 1.3× and 2× above. Six places that did not fit there are tested at it, in `mobile/test/app/largest_text_sizes_test.dart`, each beside tests at 1× that check that what the fix could move is where it was (its size, its place, its line count): the hint of `FsTextArea` takes the lines it needs, as many as the box may grow to, where it was cut at three; the grey word of an empty `FsNumberField` is drawn smaller where it is wider than its box; a set row's label keeps its word whole (`FsWholeWords`); the workout page's "‹ Back" row and clock scroll with the list where the list would have less room than one number box is tall, and in a frame where the page does not yet know their height they are drawn at the start of the list, so no frame overflows; each tab label of `FsShell` keeps 4 at each side inside its tab; and the second small caps line of `FsHeroHeader`'s large layout, Today's streak line, takes a row of its own above the round buttons where a word of it would not fit beside them. The rule in each is whether the words fit, not the text size, so a narrow enough screen or a short enough window does the same at 1×: on a screen narrower than 327 the streak line takes its own row at 1× too. On the Mac the 36 golden scenes drawn before these fixes and after them are the same pixel for pixel; the golden images themselves are compared on Windows only. Not seen on a phone, and not on Android. **Page titles** keep their words whole too (the maintainer's decision of 2026-12-11, record `2026-12-11-page-titles-that-break-inside-a-word`, choice A): `FsHeroHeader` draws its title with `FsWholeWords` at the width it gives the title, so where a word of it is wider than that room the whole title is drawn smaller, just enough for that word to fit. At 3.12× that is Today's "TODAY’S MISSION" on the iPhone SE and the iPhone 17, "STANDINGS" on all three iPhones tested and "SETTINGS" on the SE; every other title, and every title at 1×, is a plain `Text` as before. Tested in `mobile/test/design/fs_hero_header_titles_test.dart` (each tab's title at 3.12× on 375, 402 and 440 points, and at 1×); the golden images are unchanged. Not seen on a phone.

## Shared components

| Component | Used by | Status | File |
|---|---|---|---|
| `FsTheme` (two `ColorScheme`s, `TextTheme`, spacing and radius constants) | Everything | Implemented | `mobile/lib/src/design/fs_theme.dart`, `fs_colors.dart`, `fs_typography.dart`, `fs_tokens.dart` |
| `FsShell`: brand bar plus a six-destination tab bar with a top indicator | All top-level pages | Implemented. Since 2026-12-09 it asks the phone for light figures on its status bar in both themes (`FsShell.statusBar`), because the brand bar under them is dark in both. Before, the app asked for dark figures in the light theme, and an iPhone simulator in light appearance drew the clock and the battery black on the bar. After the change the same simulator (one iPhone 17, iOS 27.2) drew them white in light and in dark appearance, on 2026-12-09. Not seen on a real iPhone, and not on Android. For the phone's own bar at the foot of an Android screen it asks what the app asked before. Since 2026-12-10 (decision Workout-Q21) each tab label keeps 4 at each side inside its tab, so at the largest text sizes two labels never touch; a label that fits with the gap is drawn at its own size, as before | `mobile/lib/src/design/fs_shell.dart` |
| `FsHeroHeader`: mountain photograph, kicker, title, round action buttons; `FsReadingHeader`: the same photograph over a reading's month, date, series line, headline, tags and month line | Today, Fuel, Train, Board, Campaign, Settings, Devotional | Implemented. Today's profile button opens Settings. The magnifier opens local Help search wherever the app supplies `FsHeroActionScope`. Active round buttons have a 48 × 48 logical pixel tap target. The circle keeps its visual size and uses surrounding space for taps. Decorative actions without a handler remain inactive. S1 added the streak line beside Today's buttons and `FsReadingHeader`; S1b added the headline and the tags to it, spaced as the prototype's `.devo-head` spaces them, and balanced the line under `FsHeroHeader`'s title. A series line followed directly by the month line has 12 between them, as in the prototype (S1 had 6); no bundled reading is in that case, since every one has a headline. Since 2026-12-10 (decision Workout-Q21), in the large layout the streak line takes a row of its own above the buttons where one of its words is wider than the room the buttons leave; where every word fits it stands beside them, as before | `mobile/lib/src/design/fs_hero_header.dart` |
| `FsTag`: a small outlined pill with an icon and a caps label. Words to read, never a button. Two tones: the dark theme's accent ("Sent") and the ring's bright orange ("Spirit-led"). In the light theme both are the ring's orange: the tag stands on the dark header, where the light theme's dark-orange accent is hard to read (about 3 to 1). The prototype draws Sent in that dark orange; the maintainer chose the bright one on 2026-11-12 | A reading's "Sent" and "Spirit-led" tags | Implemented in S1b (the prototype's `.devo-tg`) | `mobile/lib/src/design/fs_tag.dart` |
| `FsRuled`: content behind a vertical rule on its left | A reading's verse (inside `FsScripture`) and its "In Jesus" paragraph | Implemented in S1b; the rule and inset were inside `FsScripture` before | `mobile/lib/src/design/fs_ruled.dart` |
| `FsBalanced`: sets a text so its lines are as even as they can be without adding a line (CSS `text-wrap: balance`) | A reading's headline, and the mission line under Today's title | Implemented in S1b. The prototype balances both (`.devo-hl`, `.mission`). It places the text at the left edge, so it is for left-to-right, start-aligned text only; a text that is cut off instead of wrapped is left as it is | `mobile/lib/src/design/fs_balanced.dart` |
| `FsCard` | Everything | Implemented | `mobile/lib/src/design/fs_card.dart` |
| `FsLabelCaps` | Everything | Implemented | `mobile/lib/src/design/fs_label_caps.dart` |
| `FsWholeWords`: a short text in a place of a known width whose words are never broken across lines. Where its widest word is wider than the room, the whole text is drawn smaller, by just enough for that word to fit; where every word fits it is a plain `Text`, which may still break between two words | The "SET 1" label of a set row; every page title in `FsHeroHeader` (since 2026-12-11) | Implemented 2026-12-10 (decision Workout-Q21) | `mobile/lib/src/design/fs_whole_words.dart` |
| `FsSectionHead`, with `FsTally` ("1 / 7") | Everything | Implemented in S1 | `mobile/lib/src/design/fs_section_head.dart` |
| `FsButton` (primary, ghost, mini) | Everything | Implemented. S1 added an optional screen-reader label, for buttons whose text is too short to stand alone ("ESV") | `mobile/lib/src/design/fs_button.dart` |
| `FsIconAction` | Everything | Planned. The hero's round buttons are private to `FsHeroHeader` for now | — |
| `FsIcon` and `FsIcons`: the prototype's line icons, drawn from its own SVG paths | Tab bar, hero buttons, brand bar, tag pills | Implemented (added in S0; no icon package is used). S1b added the arrow and the flame of the two tags | `mobile/lib/src/design/fs_icons.dart` |
| `FsBoxRow`: checkbox, small caps line, title, sub-line, points, chevron | Today, first orders, habits | Implemented in S1. Points are shown only when they are passed in | `mobile/lib/src/design/fs_box_row.dart` |
| `FsProgressRing`, `FsMeter` | Today, Fuel | Implemented in S1 | `mobile/lib/src/design/fs_progress_ring.dart`; `FsMeter` is in `fs_section_head.dart` |
| `FsSegmented` | Board, Settings, Profile, the reading's BSB / ESV tab | Implemented in S1, built from mini buttons | `mobile/lib/src/design/fs_segmented.dart` |
| `FsDialog`, shown with `showFsDialog`: a box over a dimmed page, with a small caps line, a title, content and buttons; outlined in the highlight color, or in the danger color for something that must be put right. It scrolls when its content is taller than the screen. A tap outside does nothing; Android back closes it and returns null, so every dialog treats null as its "no" | The workout prayer, the check before finishing; about 40 dialogs in the prototype | Implemented in S3 (the prototype's `.cdlg-box`) | `mobile/lib/src/design/fs_dialog.dart` |
| `FsSheet` | Bottom sheets | Planned | — |
| `FsNumberField`: a box for one number, whole or with one decimal place, with a grey word when empty, a screen-reader name, a largest value and a danger outline for a missing number. A keystroke it does not take (a second decimal digit, a letter) leaves the text as it was | Set rows of a workout | Implemented in S3 (the prototype's `numField`). Since 2026-12-10 (decision Workout-Q21) the grey word is drawn smaller, by just enough to fit, where it is wider than the box ("+ added" at large text sizes), and `FsNumberField.heightOf` gives the box's height at the phone's text size, which the workout page uses to know when its list has no room for a box | `mobile/lib/src/design/fs_number_field.dart`. Since 2026-12-16 `place` says where a box stands on its page, for tests to find it by; a box is keyed by what it holds, so one that moves keeps the keyboard and what he is typing. Nothing is drawn differently |
| `FsChevronRow`: a title over a line of detail with a "›" or a check at the right, and optionally something at the left. Three looks: a button of its own outlined in the accent color, a plain list row, and a list row raised for today. A row of a list can hold one control of its own (`action`), beside the text, or below it above 1.3 times the text size: "Move" on Train's week, its image not approved yet | Train's session row and week list | Implemented in S3 (the prototype's `chevRow`, `.wk-open` and `.wrow`) | `mobile/lib/src/design/fs_chevron_row.dart` |
| `FsCheckMark`, `FsLockMark`: the prototype's check and padlock, drawn from its paths | The logged mark of a set, a finished day, the "Locked." line | Implemented in S3, in a file of their own; to join `FsIcons` (work board) | `mobile/lib/src/design/fs_marks.dart` |
| `FsScripture` block | Devotional, workout prayer, footers | Implemented in S1 | `mobile/lib/src/design/fs_scripture.dart` |
| `FsPageBar`: a small "‹ Back" button and a small caps line | Pages opened from another: the reading, Settings, the Journal page, a journal entry, a workout | Implemented in S1 (the prototype's `.pbar`). Since S3 a long line at the right wraps instead of running off the page at large text sizes | `mobile/lib/src/design/fs_page_bar.dart` |
| `FsTextArea`: a box to write several lines in (the prototype's `textarea.field`). Page background fill, hairline outline at the base radius, accent outline when focused, body type, a muted hint, a screen-reader name; grows from its smallest height to its largest and then scrolls; stops at its length limit, counted in UTF-16 code units as the prototype's `maxlength` is, without cutting a character in half (`FsCodeUnitLimit`): typing or pasting at the end keeps what fits, and an edit anywhere else that does not fit is refused, so words already in the box are never dropped; shows no counter; optionally accepts a keyboard action and submit and editing-complete callbacks; asks the keyboard not to learn from what is typed (Android keyboards honor this, iOS has no such setting) | The "Write it down" box under a reading, the journal entry page, and Today’s private habit editor (keyboard Done saves a valid name) | Implemented in S2 | `mobile/lib/src/design/fs_text_area.dart` |
| `FsEmptyState` (dashed outline) | Rally, journal, boards | Planned. The Journal page's empty state is a line of muted text for now | — |

## Golden images

`mobile/test/app/goldens/` holds the Walk tab at 390×844, dark and light; since S2 that is the private journal with nothing written, and no image shows a tab that is still a placeholder. `mobile/test/features/journal/goldens/` holds the box under the reading, the journal with three entries, the empty journal and an open entry, each in dark and light. `mobile/test/features/today/goldens/` holds Today as it opens, Today's boxes with the devotional done, the Your two habits card, the reading as it opens, the end of the reading, a reading with the Sent tag (February 7) and a reading with the Spirit-led tag (January 3), each in dark and light. These 12 scenes account for 24 images. The two opening Today images retain their approved baseline. The other 22 await maintainer review, including both new `your_two` images and both redrawn `today_boxes` images, which now show the habits card below the boxes. They are compared on Windows only, because text is drawn slightly differently on each operating system. The `windows-goldens` CI job compares them when the change plan selects it.

How they were approved:

- **S0, 2026-11-11:** the maintainer approved Walk beside the prototype.
- **S1, 2026-11-12:** the maintainer approved the eight Today and reading images beside the [S1 captures](reference/s1-today/README.md).
- **S1b, 2026-11-12:** every one of those ten changed, because removing the stray letter spacing (see Type) moves text on every screen, and four images of tagged readings were added. The maintainer approved all 14 as redrawn.
- **S2, 2026-11-19: twelve images are not approved yet.** Drawn on Windows by an agent, not yet looked at by the maintainer beside the prototype: the eight journal images (new), `reading_end_dark.png` and `reading_end_light.png` (redrawn: the end of the reading now has the "Write it down" box above Amen), and `shell_walk_dark.png` and `shell_walk_light.png` (redrawn: the Walk tab was a placeholder card and is now the journal).
- **2026-11-21: ten images redrawn and not approved yet.** The section labels of the reading lost the prototype's two slashes, at the maintainer's direction, which redrew the eight reading images under `mobile/test/features/today/goldens/` (`reading_`, `reading_end_`, `reading_sent_` and `reading_spirit_`, dark and light) and `write_it_down_dark.png` and `write_it_down_light.png` under `mobile/test/features/journal/goldens/`. The six reading images that were approved in S1b are therefore drawn again and wait for the maintainer; the other four were already waiting. Nothing else in them changed: the BSB tab is the one open, so the longer ESV notice is not in any image.
- **After the S1b approval** the mission line on Today was balanced, which redrew `today_dark.png` and `today_light.png` once more. Those two were locked on the maintainer's condition that the line breaks on the same words as in v254's picture; `mobile/test/features/today/today_page_test.dart` checks that.

`mobile/test/features/settings/goldens/` holds Settings in dark chosen on a light phone, and in light chosen on a dark phone. The choice is decided (record `2026-12-06-settings-appearance`, B); the maintainer has not approved these images. The round search action in the Settings header adds 12 logical pixels to its height in these captures. Both choices retain the existing colors and controls.

`mobile/test/features/workout/goldens/` holds 22 images across light and dark modes, covering Train as it opens, Train's week, the days he can trade with, a week with two days traded, the workout before it is started, the workout prayer, logging sets, the finished workout (these twelve from S3), a superset drawn as one group, the journal button and the entry it opens. **The maintainer approved the twelve from S3 on 2026-11-22**, in his review of pull request #85, beside the sheets in `docs/design/reference/s3-train-workout/`. S3 also redrew Today's four images (as it opens, and its boxes), because the Workout box is now live; they were part of the same pull request and the same approval. **Train images awaiting review** (trading two days, record `2026-12-06-train-move-day`, choice A): `train_move_day_*` and `train_week_traded_*` are new, and Train's four images from S3 (`train_dark`, `train_light`, `train_week_dark`, `train_week_light`) are redrawn with "Move" on the rows. **Before that, two of the twelve were redrawn and are not approved:** `workout_live_dark.png` and `workout_live_light.png` (logging sets) now show a fourth row he added, with "Remove" under it, and "Add set" under the rows. Both buttons are the existing small button (`FsButton.mini`); no token or shared widget changed. **Six more are not approved:** the two new images of a superset (`workout_superset_dark.png`, `workout_superset_light.png`; redrawn on 2026-12-26 with "Alt", the existing small button, beside "Add set"), and `workout_before_` and `workout_prayer_`, dark and light, redrawn because the day's superset is in view on them. **Four more are new and not approved** (2026-12-26): `workout_locked_foot_` (the foot of the finished workout with "Write about this workout") and `workout_write_about_` (the entry it opens), dark and light. The superset's group is drawn on the workout page only, from tokens that exist: a bar of the accent color, 3 wide, down its left; "Superset" above it in the small caps of a stat label, in the accent color; and "A1" and "A2" before the two names in an outlined box with the base corner radius. No token or shared widget changed.

## Rules

- A feature widget never introduces its own color, font or spacing value. Add it here and in `mobile/lib/src/design/` first.
- CI fails a pull request that changes `mobile/lib/src/design/` without changing this page.
