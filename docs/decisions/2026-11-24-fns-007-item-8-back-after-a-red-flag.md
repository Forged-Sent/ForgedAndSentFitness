---
kind: decision
decision_id: 2026-11-24-fns-007-item-8-back-after-a-red-flag
title: After a red flag, is his word that he talked with his clinician enough to go on?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007
supersedes: none
code: Plan-Q5
---

## Question

Item 8 of [FNS-007](../features/plan-setup-and-screening/requirements.md): a red-flag answer stops plan building, and he sees "Talk with your clinician first", with no diagnosis and no plan, while his devotional, journal and brothers stay open to him. The mockup of 2026-11-24 has "I have talked with my clinician", which asks the questions again. Is his say-so enough to go on, or is something more needed? The four questions, with no time limit on "recent surgery", are decided (record `2026-11-28-fns-007-items-1-to-5-prototype-answers-hold`). There is no clinician inside the app, and nothing in it can check what he says. The word clinician itself is record `2026-11-24-fns-007-item-9-clinician-or-doctor`.

- **A.** He taps "I have talked with my clinician", the four questions are asked again, and a plan is built only if he now answers none. This is the mockup, and the prototype v256 does the same.
- **B.** He confirms that he talked with his clinician and was told he may train; his answer is kept as he gave it, marked cleared, and his plan is built. Claude's pick.
- **C.** No way past in the app: once he has answered a red flag, plan building stays stopped, and the rest of the app stays open to him.
- **D.** More than his word: he adds a photo of a written clearance from his clinician, kept on the phone only, and the stop is lifted.

**Why B:** it lets a man whose answer stays true, a medication he keeps taking or a surgery with no time limit, go on without answering no, and no choice lets the app check more than his word.

**A in full.** On the stop screen he taps "I have talked with my clinician". The four questions come back unticked; if he answers none, setup goes on to his plan, and if he ticks one again he is stopped again. It costs the button and a return to step 4, which setup has anyway. Later, the screening record holds only his latest answers, so it cannot show that a red flag was ever answered or cleared. Safety: the app cannot check that he talked with anyone; and a man whose answer is still true can go on only by answering no, which leaves a false answer as his record. Privacy: only his latest answers are kept, on the phone only. No scoring or licence consequence.

**Pros of A:** Simple: the questions are asked again.

**Cons of A:** A man whose answer stays true must answer no to go on · No record that a flag was cleared.

**B in full.** On the stop screen he confirms that he talked with his clinician and was told he may train. His answer stays as he gave it, marked cleared with the date, and setup goes on to his plan. A red flag he has not cleared, answered later, stops plan building again. It costs a cleared mark and its date in the screening record, a confirm step, and tests that a cleared answer does not stop the build and a new one does. Later, whether a clearance lasts or is asked again after a time has to be written down. Safety: the app cannot check what he says, as in A, but his true answer is kept and he is not led to answer no. Privacy: one more health fact, that a red flag was cleared and when, kept on the phone only and never in a group read, a board, a log line or a sync. No scoring or licence consequence.

**Pros of B:** A man whose answer stays true can go on honestly · The cleared answer and date are kept.

**Cons of B:** Rests on his word · More to build and test.

**C in full.** After a red flag, setup ends at the stop screen and stays there: no button, and no plan in the app. The rest of the app stays open to him. This is how FNS-007 stands until this record is answered. It costs the least: the stop screen alone. Later, a man his clinician cleared, or who ticked a box by mistake, cannot get a plan in the app, and a way past added later changes the stop screen and the screening record. Safety: the app gives no plan to a man who answered a red flag; he may still train without the app, with no plan and no Foundation. Privacy: as A. No scoring or licence consequence.

**Pros of C:** Costs the least.

**Cons of C:** A man cleared by his clinician, or who ticked by mistake, can never get a plan.

**D in full.** On the stop screen he adds a photo of a written note from his clinician saying he may train. The app keeps the photo on the phone only, does not read it, and lifts the stop. It costs taking or choosing a photo, storing it with the screening record, the camera or photo permission on Android and on iOS, and the privacy tests for an image. Later, the app holds a document about his health: it is in his phone backup if record `2026-11-24-fns-007-item-12-backups-sign-out-export` leaves backups on, it has to go at erase and account deletion, and a man without a written note cannot go on. Safety: the app cannot read or check the note, so it adds little over his word. Privacy: a document about his health is stored by the app, on the phone only. No scoring or licence consequence.

**Pros of D:** More than his word.

**Cons of D:** The app holds a document about his health · Camera or photo permissions and image privacy tests.

## Answer

Not answered yet.

## Consequences

The way back after a red flag is not built until this is answered. Until then a red flag stops plan building with no way past it in the app.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
