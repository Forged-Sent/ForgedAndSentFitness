---
kind: decision
decision_id: 2026-12-09-s4a-apple-sign-in-package
title: How "Continue with Apple" reaches Apple's sign-in on a phone, given that the sign_in_with_apple package is not one decision D4 covers
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: S4a slice 2, built on 2026-12-09
affects: FNS-005
supersedes: none
option: A
---

## Question

The approved [sign-in design](../design/sign-in.md) has "Continue with Apple" as one of three ways in (record `2026-11-28-sign-in-design-approved`). On a phone, that button must reach Apple's sign-in and hand the result to Firebase Authentication. The package most used for it in Flutter, `sign_in_with_apple` (version 8.2.0, MIT licence, Android, iOS, macOS and web, no security advisory found on 2026-12-09), is published on pub.dev by `aboutyou.com`, which is not a publisher the maintainer's decision D4 of 2026-12-08 covers (record `2026-12-08-d4-packages-s4a-may-add`: Google's or Flutter's own). So it is not added. Firebase's Flutter documentation also shows Apple sign-in through `firebase_auth` itself, which is already in the lockfile. Slice 2 of S4a builds Apple sign-in behind the session repository and, in the local emulator suite, signs in with the Authentication emulator's mock token. Which way should a phone reach Apple?

- **A.** Firebase Authentication's own Apple flow (`signInWithProvider` with `AppleAuthProvider`, in `firebase_auth`), with no other package. Claude's pick.
- **B.** Add `sign_in_with_apple` 8.2.0 as an exception to D4, and hand its result to Firebase.
- **C.** Leave Apple out until a cloud project exists, and offer Google and email only.

**Why A:** it is the way Firebase's own Flutter guide documents, it needs no package outside the ones D4 covers, and every choice waits on a cloud project anyway.

**A in full.** He taps "Continue with Apple" and is taken to Apple's sign-in by Firebase's own flow; whether an iPhone shows Apple's native sheet or a web page through that flow was not checked tonight. To build: nothing new in the app beyond the adapter's call; the "Sign in with Apple" capability in the iOS project (a file the Mac session owns), and Apple's service set up in a cloud project, before it can run anywhere but the emulator. Later: it follows Firebase's releases. Licence and privacy: nothing new; Apple may give an address that hides his real one.

**B in full.** He sees Apple's own sheet on an iPhone, and Apple's web page on Android. To build: the package, the same capability and cloud-project setup as A, and the step that hands its token to Firebase. Later: one package outside Google's and Flutter's own to keep up to date. Licence: MIT.

**C in full.** No Apple button until a cloud project is set up; he signs in with Google or email. To build: the button taken off the sign-in screen. Later: it changes the approved sign-in design, and Apple's App Store rules on sign-in services would have to be read before the app is sent to the App Store.

## Answer

> Slice 2: one more fix round on the High findings still standing. From now on a slice may have two fix rounds before the stop rule applies. Where sign-in is offered: choice A (Settings › Account). Apple sign-in: Firebase's own flow, no package.

## Consequences

Choice A: "Continue with Apple" will use Firebase Authentication's own Apple flow in `firebase_auth`, a package the app already has; `sign_in_with_apple` is not added. Slice 2 still builds Apple sign-in against the Authentication emulator's mock token: the real Apple sheet needs a cloud project and the iOS capability, so it stays NOT VERIFIED until both exist. This record does not decide Google sign-in. The rest of the same comment is about how the work is run, and is not recorded as a decision here.

## Source

The [maintainer’s comment on pull request 172](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/172#issuecomment-7575654200) is quoted above. The original record is on `claude/s4a-slice-02-session`.

**Preservation note, 2026-12-31.** On 2026-12-16 the maintainer [approved FNS-005 in D15](2026-12-16-d15-fns-005-approved-k85-to-k99-fixed-in-the-slices.md), with K85 through K99 to be fixed in the implementation slices.
