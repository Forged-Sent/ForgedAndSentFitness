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

The device tests of S0 to S3 walked every built screen on iPhone simulators at the phone's default text size and at the larger sizes the phone offers. At the default size nothing is cut off anywhere. At the largest sizes three things do not fit. None breaks an approved contract: FNS-003 promises that nothing overflows at 1.3 and 2.0 times the text size on a 320 by 568 screen, FNS-004 promises nothing about text size, and the design system says the shell, Today, the reading and Settings are tested without overflow at 1.3 and 2 times. An iPhone lets a man go past that: its largest Larger Text size is 3.12 times. Should the app fix these three, and how? They are numbered 1 to 3 below. Each has its own choices and a pick, and A, B and C bundle them. To choose finding by finding, answer with a note such as "1a, 2c, 3a".

- **A.** Fix all three: the whole journal hint shows, the hint in a bodyweight weight box shrinks to fit, and on a short screen the top of the workout page makes way for the set box he types in. Claude's pick.
- **B.** Fix only the workout page, so the set box he types in is always in view, and accept the two cut hints above the sizes the contracts name.
- **C.** Fix none now, and write into FNS-003 and FNS-004 what is cut or hidden at the largest text sizes, as a known limit.

**Why A:** the words that are lost are the ones that matter most in each place (the promise that only he can read his journal, what the weight box is for, and the box he is typing in), and each fix changes nothing at the default size.

**A in full.** What a man sees: at every text size the phone offers, the empty journal box shows its whole hint, a bodyweight lift's weight box shows "+ added" whole in smaller letters where it would not fit, and on the smallest iPhone at the largest size the box he taps stays in view above the keyboard. Cost: choices 1a, 2a and 3a below, three small changes to built screens, each with a widget test at 3.12 times that fails first and a device run on the simulators. Harder later: nothing much; the workout page gets a rule for when its top scrolls, which later changes to that page must keep. Privacy: 2a keeps the visible reminder that the box is for added load, not his body weight. No safety, scoring or licence consequence.

**B in full.** What a man sees: the workout page as in A; the journal hint is still cut at 3.12 times on a 402-point-wide iPhone, and "+ added" is still cut at about 2 times on the smallest iPhone and at 3.12 times on every size. Cost: choice 3a only. Harder later: the two cut hints stay on the list of known limits. Privacy: a man at those sizes sees a cut hint in the weight box, and only a screen reader tells him not to enter his body weight there.

**C in full.** What a man sees: all three as they are now; on the smallest iPhone at the largest size, what he types into a set box goes into a box he cannot see. Cost: a few lines in FNS-003 and FNS-004 and the design system. Harder later: each limit stays until a screen is changed for another reason. Privacy: as in B.

**1. The journal hint is cut short at the largest text size.**

- What a man sees: under the day's reading, under "Write it down", the empty box shows the hint "Answer it honestly. Only you can read this." At 3.12 times the text size on an iPhone 17 (402 by 874 points) the box is 183 points tall and the hint needs 244, so its last words, the privacy promise, are not shown until he types. On the iPhone 18 Pro Max (440 points wide) at 3.12 times it fits, and on the smallest iPhone (an iPhone SE, 375 by 667) at 1.94 times nothing on the journal screens or under "Write it down" was cut. Picture of 2026-12-09: none frames the empty box; the nearest is `~/fs-overnight/overnight-15-mac/shots/p3-iphone17-largest-audit/reading-saved.png` (the box after saving, at 3.12 times). The measurement is in `~/fs-overnight/overnight-15-mac/logs/p3-iphone17-largest-audit--screens_audit_test.log`.
- What the contract promises: FNS-003 (`docs/features/private-journal/requirements.md`) gives the hint word for word under "Under the day's reading", and under Accessibility: "nothing overflows at 1.3 and 2.0 times the text size on a 320 by 568 screen." 3.12 times is beyond that.
- **1a** (the pick). The empty box grows to hold its whole hint, at the sizes where the hint needs more than the box's five lines. Cost: a change in the shared text box (`FsTextArea`) or in "Write it down", one widget test at 3.12 times on a 402-point screen, and the design system page; nothing changes at the default size, so no golden image should change (they are compared on Windows only).
- **1b.** The hint stays as it is, and FNS-003 says that above 2.0 times it may be cut. Cost: one line in FNS-003.
- **1c.** The words "Only you can read this." move out of the hint into a line of their own beside the box, shown at every size and also while he types. Cost: a change of the words he reads, in FNS-003, the screen, its golden images and the parity page; it changes what he sees at the default size too.

**2. "+ added" in a bodyweight lift's weight box is cut short.**

- What a man sees: in a workout, a lift that may take added weight (a pull-up, a dip) has a weight box whose hint reads "+ added". The hint does not wrap, and it is wider than its box: on the smallest iPhone already at 1.94 times (113 points), and at 3.12 times on the iPhone 17 (126 points) and the iPhone 18 Pro Max (145 points). So he sees only the start of it. At the default size it fits on all three. Pictures of 2026-12-09: none frames the box; the workout in progress at 1.94 times on the smallest iPhone is `~/fs-overnight/overnight-15-mac/shots/se3-ax2-audit/workout-live-top.png`. The measurements are in `~/fs-overnight/overnight-15-mac/logs/se3-ax2-audit--screens_audit_test.log`, `p3-iphone17-largest-audit--screens_audit_test.log` and `promax-largest-audit--screens_audit_test.log`.
- What the contract promises: FNS-004 (`docs/features/workout-logging/feature.md`) says the only weight the app stores is the weight on the bar, or the load added to a bodyweight lift, "and the box for that says not to enter body weight". A screen reader hears that in full; on the screen "+ added" is the only hint of it. FNS-004 promises nothing about text size.
- **2a** (the pick). The hint shrinks to fit its box where it would not fit, so "+ added" is always whole. Cost: a change in the shared number box (`FsNumberField`), a widget test at 2.0 and 3.12 times on a 375-point screen, and the design system page; nothing changes at the default size.
- **2b.** The hint wraps onto two lines, and the set row grows taller at those sizes. Cost: the same widget and tests; every set row with such a box is taller at large sizes, so he scrolls more.
- **2c.** The hint stays as it is, and FNS-004 says that above about 2 times it may be cut. Cost: one line in FNS-004. A man at those sizes may not see that the box is for added load, not his body weight, which the app promises never to store.

**3. On the smallest iPhone at the largest text size, the set box he types in is hidden.**

- What a man sees: on an iPhone SE (375 by 667 points) at 3.12 times, he taps a set's box during a workout. The keyboard opens and leaves 261 points above it. The workout page's top, which does not scroll (the "Back" row with the date, and the workout clock), is taller than that, so the list of lifts under it gets no room at all: he types into a box he cannot see. In a debug build Flutter reports a layout overflow of 2.9 points at `mobile/lib/src/features/workout/presentation/workout_page.dart:437`. On the iPhone 17 and the iPhone 18 Pro Max at the same size the walk typed into set boxes with no layout error; whether the box stayed in view there was not checked. Picture: last night's walk stopped at this point and took none; the nearest, the workout prayer on that phone at that size just before, is `~/fs-overnight/overnight-15-mac/shots/se3-largest-audit/workout-prayer-end.png`. The overflow is in `~/fs-overnight/overnight-15-mac/logs/se3-largest-audit--screens_audit_test.log`.
- What the contract promises: FNS-004 lists under "Not verified" "The keyboard on a real device: that the box being typed in stays in view above it." It names no text size. The design system's list of screens tested at 1.3 and 2 times does not include the workout page.
- **3a** (the pick). While the keyboard is open and would leave the list too little room for the box he is typing in, the "Back" row and the clock scroll with the list instead of staying fixed; at every other size and screen nothing changes. Cost: a layout rule in the workout page, a widget test on a 375 by 667 screen at 3.12 times with the keyboard open that fails first, and the keyboard device test on the smallest iPhone simulator. Harder later: the page has two arrangements of its top, which later changes must keep.
- **3b.** The "Back" row and the clock always scroll with the list, at every size. Cost: a smaller change, but what every man sees changes: the clock leaves the screen when he scrolls down to log sets, the golden images of the workout page change, and FNS-004's layout from the prototype changes, so it is a contract change.
- **3c.** It stays as it is, and FNS-004 says that at the largest text sizes on the smallest iPhones the set box can be hidden by the keyboard. Cost: one line in FNS-004. A man there cannot see what he types into a set.

## Answer

Not answered yet.

## Consequences

Until this is answered nothing changes: the three stay as they are and are listed as findings of the device tests of S0 to S3 (pull request #170). Whichever is chosen, a fix is a pull request of its own on the built screen, with a widget test that fails first, the contract and the design system page updated in the same pull request, and a device run on the iPhone simulators; a golden image that changes is compared and approved on Windows. Choice 1c, 3b and every "write it into the contract" choice change an approved contract and need the maintainer's approval of that change. This record does not decide what the app does at sizes the phone does not offer, or on Android, where none of this was run.

## Source

Found by the device tests that walk every built screen (`mobile/integration_test/screens_audit_test.dart`, pull request #170, branch `claude/verify-s0-s3-ios`), run on iPhone simulators (iOS 27.2) on 2026-12-09: the iPhone 17, an iPhone SE (3rd generation) and the iPhone 18 Pro Max, at the default size, 1.94 times and 3.12 times. Written up in the report of that run as findings, not contract defects. The maintainer's instructions for the overnight run of 2026-12-09 asked for the three as one open record. A simulator is not a phone; nothing here was seen on a real iPhone or on Android.
