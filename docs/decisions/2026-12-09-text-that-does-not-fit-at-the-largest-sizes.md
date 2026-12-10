---
kind: decision
decision_id: 2026-12-09-text-that-does-not-fit-at-the-largest-sizes
title: What should a built screen do where its words do not fit at the largest text sizes?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-09 on the Mac (device tests of S0 to S3 on iPhone simulators)
affects: FNS-004, FNS-003
supersedes: none
code: Workout-Q21
---

## Question

The device tests of S0 to S3 walked every built screen on iPhone simulators at the phone's default text size and at the larger sizes the phone offers, and a picture was then taken of each thing found. At the default size the walk found nothing cut off on the three simulators it ran on. At larger sizes four things do not fit; each is in a picture named below, taken on 2026-12-09 on a simulator, which is not a phone. None breaks an approved contract: FNS-003 promises that nothing overflows at 1.3 and 2.0 times the text size on a 320 by 568 screen, FNS-004 promises nothing about text size, and the design system says the shell, Today, the reading and Settings are tested without overflow at 1.3 and 2 times. An iPhone lets a man go past that: its largest Larger Text size is 3.12 times. Should the app fix these four, and how? They are numbered 1 to 4 below. Each has its own choices and a pick, and A, B and C bundle them. To choose finding by finding, answer with a note such as "1a, 2c, 3a, 4a".

- **A.** Fix all four: the whole journal hint shows, the hint and the set label of a set row fit their places, and on a short screen the top of the workout page makes way for the set box he types in. Claude's pick.
- **B.** Fix only the top of the workout page, so the set box he types in is in view, and accept the cut hints and the broken set label at large text sizes.
- **C.** Fix none now, and write into FNS-003 and FNS-004 what is cut or hidden at the largest text sizes, as a known limit.

**Why A:** what is lost matters in each place (the promise that only he can read his journal, what the weight box is for, which set he is on, and the box he is typing in), and each fix is meant to change nothing at the default size on the phones tested, which its tests must show.

**A in full.** What a man sees: at the sizes tested, the empty journal box shows its whole hint, a bodyweight lift's weight box shows "+ added" whole in smaller letters where it would not fit, the set label reads "SET 1" with its word whole, and on the smallest iPhone at the largest size the box he taps is in view above the keyboard. Cost: choices 1a, 2a, 3a and 4a below, four changes to built screens, each with a widget test at 3.12 times that fails first and a device run on the simulators; 3a is the largest. Harder later: nothing much; the workout page gets a rule for when its top scrolls, which later changes to that page must keep. No privacy, safety, scoring or licence consequence.

**B in full.** What a man sees: the workout page's top as in A; the journal hint, "+ added" and the set label stay as the pictures show them. Cost: choice 3a only. Harder later: the other three stay on the list of known limits. Privacy: the line above a bodyweight lift's sets still says to enter only added weight, never his body weight; only the box's own hint is cut.

**C in full.** What a man sees: all four as they are now; on the smallest iPhone at the largest size, no set row is on the screen while he types into one. Cost: a few lines in FNS-003 and FNS-004 and the design system. Harder later: each limit stays until a screen is changed for another reason. Privacy: as in B.

**1. The journal hint is cut short at the largest text size.**

- What a man sees: under the day's reading, under "Write it down", the empty box shows the hint "Answer it honestly. Only you can read this." At 3.12 times on the iPhone 17 (402 by 874 points) it reads "Answer it honestly. Only you can read …", and on an iPhone SE (375 by 667) "Answer it honestly. Only you can rea…": the privacy promise is cut, while the box has room below the hint. The cut is the hint's own limit of three lines (`hintMaxLines: 3` in `mobile/lib/src/design/fs_text_area.dart`), not the box's height. On the iPhone 18 Pro Max (440 points wide) at 3.12 times the walk found it whole, and on the SE at 1.94 times the walk found nothing cut under "Write it down" or on the journal screens. Pictures: `~/fs-overnight/overnight-16-mac/shots/pic2-iphone17-largest-pictures/journal-hint.png` and `~/fs-overnight/overnight-16-mac/shots/pic2-se3-largest-pictures/journal-hint.png`. The walk's measurement: `~/fs-overnight/overnight-15-mac/logs/p3-iphone17-largest-audit--screens_audit_test.log`.
- What the contract promises: FNS-003 (`docs/features/private-journal/requirements.md`) gives the hint word for word under "Under the day's reading", and under Accessibility: "nothing overflows at 1.3 and 2.0 times the text size on a 320 by 568 screen." 3.12 times is beyond that.
- **1a** (the pick). The hint may take as many lines as it needs, and the empty box grows with it where it would not otherwise hold them. Cost: a change in the shared text box (`FsTextArea`: its three-line limit on the hint), one widget test at 3.12 times on a 402-point screen that fails first, and the design system page. Where the hint already fits, as at the default size, nothing should change, so no golden image should change; that is checked on Windows, where they are compared.
- **1b.** The hint stays as it is, and FNS-003 says that above 2.0 times it may be cut. Cost: one line in FNS-003.
- **1c.** The words "Only you can read this." move out of the hint into a line of their own beside the box, shown at every size and also while he types. Cost: a change of the words he reads, in FNS-003, the screen, its golden images and the parity page; it changes what he sees at the default size too.

**2. "+ added" in a bodyweight lift's weight box is cut short.**

- What a man sees: in a workout, a lift that may take added weight (a pull-up, a dip) has a weight box whose hint reads "+ added". The hint is one line that does not wrap, and its end fades where the box ends (`maxLines: 1`, `TextOverflow.fade` in `mobile/lib/src/design/fs_number_field.dart`). On the SE it reads "+ adde" already at 1.94 times; at 3.12 times on the iPhone 17 it reads "+ add". The walk also measured it too wide at 3.12 times on the SE and the iPhone 18 Pro Max. At the default size it fits on all three. Above the lift's sets the page says, in full at every size: "Bodyweight lift. Leave the + box empty unless you add weight with a belt, vest or plate, and enter only that added weight, never your body weight." Pictures: `~/fs-overnight/overnight-16-mac/shots/pic2-se3-ax2-pictures/added-hint.png` and `~/fs-overnight/overnight-16-mac/shots/pic2-iphone17-largest-pictures/added-hint.png`. The walk's measurements: `~/fs-overnight/overnight-15-mac/logs/se3-ax2-audit--screens_audit_test.log`, `p3-iphone17-largest-audit--screens_audit_test.log` and `promax-largest-audit--screens_audit_test.log`.
- What the contract promises: FNS-004 (`docs/features/workout-logging/feature.md`) says the only weight the app stores is the weight on the bar, or the load added to a bodyweight lift, "and the box for that says not to enter body weight". The line above the sets says it on the screen; a screen reader hears it with the box. FNS-004 promises nothing about text size.
- **2a** (the pick). The hint shrinks to fit its box only where it would not fit, so "+ added" is whole at every size tested. Cost: a change in the shared number box (`FsNumberField`), a widget test at 2.0 and 3.12 times on a 375-point screen that fails first, and the design system page; where the hint fits, as at the default size, nothing changes.
- **2b.** The hint wraps onto two lines, and the set row grows taller at those sizes. Cost: the same widget and tests; every set row with such a box is taller at large sizes, so he scrolls more.
- **2c.** The hint stays as it is, and FNS-004 says that at large text sizes it may be cut. Cost: one line in FNS-004. The box reads less clearly at a glance; the line above the sets still names "the + box" and says never to enter his body weight.

**3. On the smallest iPhone at the largest text size, the set box he types in is hidden.**

- What a man sees: on an iPhone SE (375 by 667 points) at 3.12 times, he taps a set's box during a workout and the number keyboard opens. Above it the page shows only its top, which does not scroll (the "‹ Back" row with the date, and the workout clock), and no set row: the list of lifts under the top gets no height at all (measured: the list runs from 351 to 351 points), so the box he types into is not on the screen. A debug build reports a layout overflow of 2.9 points at `mobile/lib/src/features/workout/presentation/workout_page.dart:437`, where the top and the list share one column, and draws its warning stripe there. On the iPhone 17 at 3.12 times and on the SE at 1.94 times the list keeps 110 and 125 points above the keyboard. Picture: `~/fs-overnight/overnight-16-mac/shots/pic2-se3-largest-pictures/keyboard-open.png`; for comparison `~/fs-overnight/overnight-16-mac/shots/pic2-iphone17-largest-pictures/keyboard-open.png`. The overflow was first seen in `~/fs-overnight/overnight-15-mac/logs/se3-largest-audit--screens_audit_test.log`.
- What FNS-004 says: it lists under "Not verified" "The keyboard on a real device: that the box being typed in stays in view above it." That is a check still owed, not a promise, and it names no text size. The design system's list of screens tested at 1.3 and 2 times does not include the workout page.
- **3a** (the pick). While the keyboard is open and would leave the list too little room for the box he is typing in, the "‹ Back" row and the clock scroll with the list instead of staying fixed, and the list brings that box into view above the keyboard. Where the list has room for the box, nothing changes: on the phones and sizes tested, that is every case but the smallest iPhone at 3.12 times (a very short window or a tall keyboard could also bring it on at the default size, which the test must allow for). Cost: the largest of the four. A layout rule in the workout page; keeping the box he types in, its focus and what he typed when the top moves into the list; a widget test on a 375 by 667 screen at 3.12 times with the keyboard open that fails first and requires the whole box to be in view above the keyboard; and the keyboard device test on the smallest iPhone simulator. Harder later: the page has two arrangements of its top, which later changes must keep.
- **3b.** The "‹ Back" row and the clock always scroll with the list, at every size. Cost: a smaller change, but what every man sees changes: the clock leaves the screen when he scrolls down to log sets, the page scrolls differently from the prototype it was built from (the parity page records that), and the golden images of the workout page must be compared again on Windows. FNS-004 describes what the clock shows, not that it stays fixed, so its words may not need to change.
- **3c.** It stays as it is, and FNS-004 says that at the largest text sizes on the smallest iPhones the set box can be hidden by the keyboard. Cost: one line in FNS-004. A man there cannot see what he types into a set.

**4. The set label breaks inside its word at the largest text size.**

- What a man sees: at the start of each set row the label "SET 1", "SET 2" stands in a column 52 points wide (`workout_page.dart`, the set row). At 3.12 times on the iPhone 17 the word itself is wider than that, so it breaks inside the word: "SE" on one line and "T 1" under it. At 1.94 times on the SE the word fits and only the number goes to the next line ("SET" over "2"). Found in a picture taken for this record; the walk does not look for a word broken across lines, so it did not report this, and other such breaks may exist. Picture: `~/fs-overnight/overnight-16-mac/shots/pic2-iphone17-largest-pictures/added-hint.png` (the label is at the left of each row).
- What the contract promises: nothing about text size (FNS-004).
- **4a** (the pick). The label shrinks to fit its column only where its word would not fit, so "SET" stays whole. Cost: a change in the set row, a widget test at 3.12 times on a 402-point screen that fails first; where it fits, nothing changes.
- **4b.** The label's column grows at large sizes. Cost: the reps and weight boxes get narrower, which cuts "+ added" (finding 2) and the reps hint sooner.
- **4c.** It stays as it is, and FNS-004 says so. Cost: one line in FNS-004.

## Answer

Not answered yet.

## Consequences

Until this is answered nothing changes: the four stay as they are and are listed as findings of the device tests of S0 to S3 (pull request #170). Whichever is chosen, a fix is a pull request of its own on the built screen, with a widget test that fails first, the contract and the design system page updated in the same pull request, and a device run on the iPhone simulators; a golden image that changes is compared and approved on Windows. Choice 1c and every "write it into the contract" choice (1b, 2c, 3c, 4c, and C) change the words of an approved contract and need the maintainer's approval of that change; 3b changes how the workout page scrolls against the prototype. This record does not decide what the app does at sizes the phone does not offer, or on Android, where none of this was run.

## Source

Found by the device tests that walk every built screen (`mobile/integration_test/screens_audit_test.dart`, pull request #170, branch `claude/verify-s0-s3-ios`), run on iPhone simulators (iOS 27.2) on 2026-12-09: the iPhone 17, an iPhone SE (3rd generation) and the iPhone 18 Pro Max, at the default size, 1.94 times and 3.12 times. Written up in the report of that run as findings, not contract defects. The maintainer's instructions for the overnight run of 2026-12-09 asked for findings 1 to 3 as one open record, and for any further layout question found that night to be added to it: finding 4 was seen in the pictures taken for this record that evening, with a device test made only for the pictures and not in the repository, on the same simulators (iOS 27.2). The pictures and logs are on the Mac where the tests ran, not in the repository. A simulator is not a phone; nothing here was seen on a real iPhone or on Android.
