---
kind: decision
decision_id: 2026-12-09-s4a-where-sign-in-is-offered
title: Where a man using the app signed out is offered sign-in
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: S4a slice 2, built on 2026-12-09
affects: FNS-005
supersedes: none
option: A
---

## Question

A man may use the app before he signs in (decision Q10), and S4a builds sign-in by Apple, Google, or email and password behind the 18+ terms box (record `2026-11-28-sign-in-design-approved`). The approved sign-in design lists the sign-in screen and Settings › Sign-in & security, but no record says where the signed-out app offers sign-in in the first place; the Atlas lists that path as undecided ("Where sign-in is offered"). Slice 2 of S4a had to put the way in somewhere to be used at all. Where should a man who uses the app signed out find it?

- **A.** In Settings, under "Account": "Sign in", with a line that says everything is kept on this phone only until he does. Nothing asks him. Claude's pick.
- **B.** Right after the first-launch terms page, a sign-in screen with "Not now"; after that, in Settings as in A.
- **C.** A line on Today while he is signed out, "Sign in to keep your days on your account", that opens the sign-in screen; and in Settings as in A.

**Why A:** it asks nothing of a man who wants to use the app signed out (Q10), it is where the approved design already puts his account's other actions, and B or C can be added later without moving A.

**A in full.** He opens Settings from Today's round profile button and finds "Account: Not signed in. Everything is kept on this phone only." with a "Sign in" button. Built in slice 2 as it stands. Later: easy to add B or C beside it. It may be found late by a man who never opens Settings, so his days stay on one phone longer. No privacy or scoring consequence.

**B in full.** The first launch is two screens before Today: the terms, then sign-in with "Not now". Costs a screen state and its tests, and a rule for when "Not now" asks again (never, or once more later). It makes the first launch longer for a man who wants to try the app first, which Q10 allows. No privacy or scoring consequence.

**C in full.** Today carries one more line while he is signed out, and the line goes once he signs in. Costs a line on Today, its golden images and its tests; Today's images change. It keeps sign-in in sight without asking. No privacy or scoring consequence.

## Answer

> Slice 2: one more fix round on the High findings still standing. From now on a slice may have two fix rounds before the stop rule applies. Where sign-in is offered: choice A (Settings › Account). Apple sign-in: Firebase's own flow, no package.

## Consequences

Choice A: the way into sign-in from the signed-out app is "Sign in" under Settings › Account, as slice 2 builds it. Nothing asks him to sign in at first launch or on Today. It does not decide Settings › Sign-in & security, which is slice 9's, or adoption ("Are these yours?"), which is slice 5's. The rest of the same comment (a second fix round for slice 2, and two fix rounds for each slice before the stop rule) is about how the work is run, not about the product, and is not recorded as a decision here.

## Source

The [maintainer’s comment on pull request 172](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/172#issuecomment-7575654200) is quoted above. The original record is on `claude/s4a-slice-02-session`.

**Preservation note, 2026-12-31.** On 2026-12-16 the maintainer [approved FNS-005 in D15](2026-12-16-d15-fns-005-approved-k85-to-k99-fixed-in-the-slices.md), with K85 through K99 to be fixed in the implementation slices.
