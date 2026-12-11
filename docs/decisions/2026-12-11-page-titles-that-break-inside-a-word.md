---
kind: decision
decision_id: 2026-12-11-page-titles-that-break-inside-a-word
title: At the largest text sizes, a page title stays in whole words and is drawn smaller where a word would break
status: decided
decided_on: 2026-12-11
decided_by: maintainer
recorded_from: conversation of 2026-12-11
affects: FNS-002, FNS-015, FNS-006
supersedes: none
option: A
---

## Question

At the largest text sizes, may a page's title break inside one of its words, or should it be drawn smaller so that every word stays whole?

At the largest text size an iPhone offers (3.12 times the default), one word of a page's title can be wider than the room the page header gives the title (the screen's width less 16 points at each side), and the title then breaks inside that word. On an iPhone SE (3rd generation, 375 by 667 points) at 3.12 times, Today's title "TODAY’S MISSION" reads "TODAY’" on one line and "S" under it. What else was found, measured with the app's own fonts by a test on the Mac and not seen on a screen: at 3.12 times the same title also breaks on the iPhone 17 (402 by 874); Board's title "STANDINGS" breaks on the SE, the iPhone 17 and the iPhone 18 Pro Max (440 by 956), and on the SE already at 2.76 times; Settings' title "SETTINGS" breaks on the SE. The titles of Train, Fuel, Rally and My journal (the page the Walk tab opens) fit on all three. At the default size every title fits on all three.

Already decided around it: Workout-Q21 (record `2026-12-09-text-that-does-not-fit-at-the-largest-sizes`, in the same pull request) fixed six things that did not fit at the largest sizes. One of them was the set label "SET 2", which broke inside its word; it is now drawn smaller, by just enough for its widest word to fit. That record does not cover other words, and the device walk of the screens does not look for a word broken across lines. This question was found in the pictures taken for that pull request.

- **A.** Every page title stays in whole words: where one of its words is wider than the room for the title, the whole title is drawn smaller, just enough for that word to fit, as the set label is. Claude's pick.
- **B.** A page title may break inside a word at the largest text sizes, and FNS-002 and the design system say so, as a known limit.

**Why A:** it is the rule Workout-Q21 already chose for the set label, and at the default size it changes nothing.

**A in full.** What a man sees: at the largest size, a title that would break is drawn a little smaller and whole. On the SE, "TODAY’S MISSION" about a tenth smaller, "STANDINGS" about a sixth, "SETTINGS" by a hair. A title that fits is drawn as now; at the default size every title fits on the three iPhones and on the screen of the golden images, so they are drawn as now and no golden image should change (a test checks that, and Windows compares the images). To build: the page header (`mobile/lib/src/design/fs_hero_header.dart`) draws its title with the widget Workout-Q21 added for the set label (`FsWholeWords`), at the width the header gives it, and keeps it a heading for a screen reader with the title as its label, as now; for each title, a test at 3.12 times on the SE, the iPhone 17 and the Pro Max that no word breaks, and one at the default size that nothing moves; a line in the design system. Makes harder later: nothing; a longer title chosen later is kept whole in the same way. No privacy, safety, scoring or licence consequence.

**B in full.** What a man sees: as now. On the smallest iPhone at the largest size, Today’s title reads "TODAY’" over "S"; Board’s and Settings’ titles are measured to break inside a word too, though where they break was not seen. A screen reader is given each title whole, as now: the header gives it the title as its label. To build: a line in the design system, whose page header is shared by every page, Board and Settings included, and one in FNS-002 for Today; no code. Makes harder later: if the walk is ever taught to look for words broken across lines, it has to be told which ones are accepted. No privacy, safety, scoring or licence consequence.

## Answer

> Yea record A

The maintainer's message of 2026-12-11 in the project conversation, quoted as far as it answers this record; the rest of that message was about other work. A is "Every page title stays in whole words": where one of its words is wider than the room for the title, the whole title is drawn smaller, just enough for that word to fit, as the set label is.

## Consequences

Built on branch `claude/s0-s3-follow-ups` (overnight 20, 2026-12-11): `FsHeroHeader` draws its title with `FsWholeWords`, with a test for each tab's title at 3.12 times on the three iPhones' widths and at the default size, and a line in the design system; the golden images are unchanged. Not seen on a phone. Waits on it: the page titles of Today, Board and Settings (the page header shared by every tab, `fs_hero_header.dart`), and the design system's lines on the largest text sizes. Nothing else is held for it. It does not decide other words that may break at the largest sizes, such as a button or a line in a card, nor whether the device walk looks for words broken across lines. Board (FNS-006) and Settings (FNS-015) are proposed, not approved; only their page titles are asked about here.

## Source

Found on 2026-12-11 in the pictures taken for Workout-Q21 on pull request 173 (branch `claude/open-layout-questions`), on an iPhone SE (3rd generation) simulator, iOS 27.2, at 3.12 times. The other titles were measured on the Mac by a test that was not committed, with the app's fonts, at 1.94, 2.35, 2.76 and 3.12 times, against the width the page header gives a title on each of the three iPhones. Neither was run on a phone.

Answered in the maintainer's message of 2026-12-11 in the project conversation, recorded on pull request 173. It is decided only once he merges that pull request.
