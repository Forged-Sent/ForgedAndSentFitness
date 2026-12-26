---
kind: decision
decision_id: 2026-12-06-workout-share
title: After he finishes a workout, can he share it, and where?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004, FNS-012
supersedes: none
atlas_item: c-workout-share
code: Workout-Q17
option: B
proposed_by: sfcsmithc-afk
answer_number: 261
---

## Question

A finished workout locks into a summary on his phone, and nothing leaves the phone (FNS-004, approved). In the prototype, finishing opens "Share the work": an image of the workout (title, time, pounds moved, the lifts and any PRs) that he can save, a "Post to Rally" that puts a card of it in his group's room with a message and a photo or video, and an Instagram share that earns points. Q1 leaves the Instagram share out until scoring is decided. Rally is the proposed contract FNS-012, whose first release is its own open record. After he finishes a workout, can he share it, and where?

- **A.** An image of the finished workout that he can save to his phone or send with the phone share sheet; nothing is posted inside the app.
- **B.** As A, and "Post to Rally" once Rally has posts, showing him the card and his message before anything is sent. Claude's pick.
- **C.** No sharing: the summary stays on his phone.

**Why B:** the brothers seeing the work is what Rally is for, and nothing leaves the phone until he looks at it and taps.

**A in full.** He sees "Share" on the summary, an image of it, and the phone's own share sheet. It costs a small slice: drawing the image from the summary, the share sheet and tests. Later, Rally can take the same image. Privacy: the image holds only the list above; once he sends it outside the app the app has no hold on it. No scoring or licence consequence; the Instagram share and its points stay out (Q1).

**Pros of A:** Small slice · Rally can reuse the image later.

**Cons of A:** Once sent outside the app, he has no control over it.

**B in full.** He sees A, and "Post to Rally" with a preview of the card and a message box he can change. It costs A and the post, which waits for Rally itself (FNS-012) and follows its rules on who sees a post, report and block. Later, Rally's record on what a post may contain (`2026-12-05-rally-post-contents`) decides the photo or video he may add; the card itself holds only the list above, which this contract owns. Privacy: the card goes to his group only, as Rally decides; the message is his own words. Scoring: none; a post that checks a box is Rally's question (`2026-12-05-rally-call-box`). No licence consequence.

**Pros of B:** His brothers see the work, which is what Rally is for · Nothing is sent until he previews and taps.

**Cons of B:** Waits on Rally being built and its rules.

**C in full.** He sees the summary only. It costs nothing. Later, sharing is added on its own. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing · Nothing leaves the phone.

**Cons of C:** No way to share a workout.

In every choice that shares, the image and the card hold only these: the title the plan gives the day, or "My own workout" for one of his own (never a name he typed); the date; how long it took; pounds moved; each lift as the library name of the movement he did, with its sets as logged, and an exercise he typed by name (if record `2026-12-06-workout-add-exercise-and-own-workouts` allows one) as "Another exercise"; and a PR mark if record `2026-12-06-workout-personal-records` chooses one. Never a note, a planned movement or "Swapped from", a set not counted, or anything about his body. The image and a Rally card are each tested against that list, with a sensitive name typed both for a workout of his own and for an exercise.

## Answer

**B.** As A, and "Post to Rally" once Rally has posts, showing him the card and his message before anything is sent.

Proposed by sfcsmithc-afk in [answer 261](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/261). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Share to Rally" and "Workout image" items of the workout page, in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks them BLOCKED; and the Atlas item `c-workout-share`. Choice B also waits on FNS-012 and its records.

This record does not decide anything about Rally itself, Instagram (Q1) or points, and it does not approve the section.

## Source

FNS-004 ("Nothing leaves his phone"); Q1 on the Decisions page; FNS-012 (`docs/features/rally/requirements.md`) and its records; the prototype v254 (`openWorkoutShare`, `openWorkoutImage`, `openShare` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 261](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/261), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
