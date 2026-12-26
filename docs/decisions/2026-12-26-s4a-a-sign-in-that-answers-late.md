---
kind: decision
decision_id: 2026-12-26-s4a-a-sign-in-that-answers-late
title: What happens when a sign-in goes through after the app said it had no answer
status: open
decided_on:
decided_by: maintainer
recorded_from: the failure design of S4a slice 2 (pull request 172), 2026-12-26
affects: FNS-005
supersedes: none
---

## Question

He ticks the 18+ box and signs in. The server does not answer for half a minute, so the app says so and lets him go on signed out. Then the answer comes after all, and he is signed in. What should the app do? The contract decides that his own file opens after a sign-in and that his account needs its own agreement (record `2026-12-06-terms-before-sign-in`). It does not say what a late one does.

- **A.** The app goes to his account. If his account has not agreed on this phone, the terms page asks him first. Claude's pick.
- **B.** The app signs him out again at once and stays as it was. He signs in again when he wants to.

**Why A:** it does what he asked for, and nothing is recorded for his account that he does not agree to on the page.

**A in full.** What he sees: the screen he was on gives way to "Opening your file", then to the terms page or to his own Today. Something he was typing in the signed-out profile at that moment, and had not saved, is lost. Cost: nothing more; it is how the app follows any change of session. Harder later: nothing. Privacy: only his own file is opened, after his own sign-in. If he has handed the phone to someone else within that time, that person sees his account.

**Pros of A:** he gets what he asked for · no second try

**Cons of A:** the screen changes under him · someone he has handed the phone to could see his account

**B in full.** What he sees: nothing changes. The next sign-in works as usual. Cost: one more step at the end of a late sign-in, and its tests. Harder later: a slow network can make him try several times. Privacy: his account is never shown to anyone he was not expecting.

**Pros of B:** nothing changes under him · his account is never shown when he has gone on

**Cons of B:** he has to sign in again · on a slow network it can happen each time

## Answer

Not answered yet.

## Consequences

Waits on it: the end of a late sign-in in S4a slice 2 (pull request 172), one place in the app. Until it is answered the slice builds A. Nothing else of S4a waits on it.

## Source

The failure design of S4a slice 2, [session-states.md](../features/sign-in-own-data-sync/session-states.md), written 2026-12-26 on branch `claude/s4a-slice-02-session` (pull request 172).
