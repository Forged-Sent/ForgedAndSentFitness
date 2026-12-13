---
kind: decision
decision_id: 2026-11-24-fns-007-item-9-clinician-or-doctor
title: Do the health screens say clinician, doctor, or both?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007, FNS-008
supersedes: none
code: Plan-Q6
---

## Question

Item 9 of [FNS-007](../features/plan-setup-and-screening/requirements.md): the setup flow says "clinician" ("Talk with your clinician first"); the pain screens of [FNS-008](../features/session-check-in-and-pain/requirements.md) say "doctor", as the maintainer put it on 2026-11-24. One word for both, or each as it stands? Neither screen is built. The workout library's coaching notes say "Check with your doctor first" (`seed/workout-themes.json`), and its swap disclaimer says "see a clinician" (`seed/alternates.json`). The emergency line on FNS-008's Stop screen is a record of its own (`2026-12-05-emergency-line-words`) and is not changed by this one.

- **A.** "Doctor" on every health screen, in setup and on the pain screens. Claude's pick.
- **B.** "Clinician" on every health screen, the pain screens included.
- **C.** Each as it stands: "clinician" in setup, "doctor" on the pain screens.

**Why A:** it is the word the maintainer used on 2026-11-24 and the word the workout library already uses, and one word tells a man it is the same advice on every screen.

**A in full.** Setup's stop screen reads "Talk with your doctor first", any button of item 8 says doctor too (record `2026-11-24-fns-007-item-8-back-after-a-red-flag`), and FNS-008's rest and Stop · Pain screens stay as written. It costs one word changed in FNS-007's screens, before any is built. Later, every new health screen uses the same word. Safety: the word is plain, but a man whose care is with a nurse practitioner or a physical therapist may wonder whether that counts. No privacy, scoring or licence consequence.

**Pros of A:** The maintainer's word and the library's · One word for the same advice everywhere.

**Cons of A:** A man whose care is not from a doctor may feel left out.

**B in full.** Every screen that sends him to someone says "clinician", FNS-008's included, which changes the word the maintainer used there. It costs one word changed in FNS-008's screens, before any is built. Later, the workout library's coaching notes still say "doctor" unless they change too. Safety: the word covers whoever cares for him, but some men may not know it. No privacy, scoring or licence consequence.

**Pros of B:** Covers whoever cares for him.

**Cons of B:** Some men may not know the word · Library notes still say doctor.

**C in full.** Setup says "clinician"; FNS-008's rest and Stop · Pain screens say "doctor". It costs nothing. Later, each new health screen has to pick one of the two. Safety: a man may wonder whether a clinician and a doctor are different people to see. No privacy, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** A man may wonder if they are different people · Each new screen must pick one.

## Answer

Not answered yet.

## Consequences

The words of the stop screen in setup, and of the pain screens, are settled by this answer.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
