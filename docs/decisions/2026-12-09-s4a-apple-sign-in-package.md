---
kind: decision
decision_id: 2026-12-09-s4a-apple-sign-in-package
title: How "Continue with Apple" reaches Apple's sign-in on a phone, given that the sign_in_with_apple package is not one decision D4 covers
status: open
decided_on:
decided_by: maintainer
recorded_from: S4a slice 2, built on 2026-12-09
affects: FNS-005
supersedes: none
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

Not answered yet.

## Consequences

Waits on it: how the real Apple sign-in is reached on a phone. Slice 2 builds the button, the session repository's Apple sign-in and its tests with the Authentication emulator's mock token; the real sign-in on a phone stays NOT VERIFIED until this is answered and a cloud project exists, whatever the answer. This record does not decide Google sign-in: its package `google_sign_in` is published by `flutter.dev` and is covered by D4, but nothing can run it without a cloud project either, and slice 2 does not add it.

## Source

Found while building S4a slice 2 on 2026-12-09, branch `claude/s4a-slice-02-session`, on checking each package against D4, as the maintainer's instructions for that night ask.
