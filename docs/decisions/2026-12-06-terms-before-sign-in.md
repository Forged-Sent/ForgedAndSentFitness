---
kind: decision
decision_id: 2026-12-06-terms-before-sign-in
title: Does a man who uses the app without signing in agree to the terms first?
status: decided
decided_on: 2026-12-08
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed terms section of FNS-005
affects: FNS-005
supersedes: none
option: A
updated: FNS-005, P19, docs/knowledge/WORK.md
atlas_item: c-legal
code: S4a-Q1
---

## Question

A man may use the app before he signs in (Q10). S4a puts the 18+ terms box on the sign-in screen (the sign-in design, decided 2026-11-28), shows marked placeholder text and runs in the emulator only until the terms text exists (record `2026-11-28-s4a-o5-terms-placeholder`); which text and version is parked in S4b (B16). The app gives a man a training program before he signs in, and nothing asks him to agree to anything until he does. Prototype v254 shows a "Before you begin" page first, with "Not medical advice", an 18+ box and "I agree". Does a man who uses the app without signing in agree to the terms first?

- **A.** Yes: at first launch, before anything else, he ticks that he is 18 or older and agrees to the terms; that agreement is kept on the phone, and an account still gets its own at sign-in. This is close to what the prototype does. Claude's pick.
- **B.** No: he agrees only when he signs in, at the 18+ box on the sign-in screen, and uses the app signed out with no agreement.
- **C.** A short notice at first launch, that the app is not medical advice and is for men 18 and older, with one tap to go on and nothing recorded; the agreement itself at sign-in.

**Why A:** the app hands him a training program before he has an account, so the health release and who may use the app belong before his first workout, not only before his account.

**A in full.** He opens the app for the first time and sees the terms page before Today: what he agrees to, the 18+ box and "I agree"; the app opens once he agrees, and Settings shows the version and the day. When he signs in he still ticks the 18+ box on the sign-in screen, as S4a decides, and that is what the server records for his account: the agreement made signed out is never sent, so on a phone two men share, one man's agreement is never recorded against the other's account. It costs a first-launch page, an agreement kept on the phone with its version and time, and tests that the app does not go past the page until he agrees and that a signed-out agreement is never sent at sign-in. Later, the page shows O5's marked placeholder and runs in the emulator only until the text exists (B16), so the app cannot reach a real man signed out before then either; a new version of the terms asks again, signed in or not. Privacy: the agreement kept on the phone holds only a version and a time. Safety: he is told the app is not medical advice before his first workout. No scoring or licence consequence.

**B in full.** He opens the app and goes straight to Today; he sees the terms only at the 18+ box on the sign-in screen, which stays as S4a decides it. It costs nothing beyond S4a. Later, a man who never signs in never sees the terms or the health release, and nothing in the app asks his age. Privacy: nothing recorded until he signs in. Safety: nothing tells him the app is not medical advice before his first workout, unless another page does. No scoring or licence consequence.

**C in full.** At first launch he reads a short notice and taps to go on; nothing is kept; the agreement is the 18+ box on the sign-in screen, as S4a decides it. It costs one page and its test. Later, the notice and the terms say some of the same things in two places, and nothing shows that he saw the notice. Safety: he is told the app is not medical advice before his first workout; his age is stated to him, not agreed by him. No privacy, scoring or licence consequence.

## Answer

**A.** Yes: at first launch, before anything else, he ticks that he is 18 or older and agrees to the terms; that agreement is kept on the phone, and an account still gets its own at sign-in.

The maintainer's own answer, D3 of his written instructions for the overnight run of 2026-12-08:

> D3. S4a-Q1, choice A: at first launch, before anything else, he ticks that he is 18 or older and agrees to the terms; that agreement is kept on the phone, and an account still gets its own at sign-in.

## Consequences

What waited on it: the Atlas item `c-legal` ("The terms gate outside sign-in") and the proposed terms section of FNS-005 (`docs/features/sign-in-own-data-sync/requirements.md`). Which terms text and version the app shows stays parked in S4b (B16), and is not asked here.

With choice A, FNS-005 gains the first-launch terms page: its requirements, design and tasks pages, and slice 2 of prompt P19, are brought into line by the pull request that records this answer. Where the agreement is kept on the phone, when the page is shown again and what an erase leaves are proposals in that contract, approved or changed with it; the answer decides that the page comes first, that the agreement is kept on the phone, and that an account still makes its own at sign-in.

This record does not approve FNS-005 or change its sign-in design.

## Source

The Atlas item `c-legal` ("S4a builds the 18+ box on the sign-in screen with placeholder text (O5). Whether a man using the app signed out must agree first is not written."). The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the "Before you begin" page (`lg-gate`), `drawLegalSettings` and `openLegalDoc`, described here and not decided. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-legal`.

Recorded on 2026-12-08 from the maintainer's written instructions for the overnight run of that day, under "My decisions of 2026-12-08", where this is D3, by the pull request for branch `claude/s4a-known-problems`. It is decided only once that pull request is merged.
