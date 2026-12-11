---
kind: decision
decision_id: 2026-12-05-emergency-line-words
title: What are the words of the one emergency line on the Stop screen?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the record of 2026-11-28 on FNS-008 item 7
affects: FNS-008
supersedes: none
atlas_item: emergency-words
code: Check-in-Q6
---

## Question

The Stop screen of the check-in and pain flow carries one fixed emergency line, with no symptom list, no questions and nothing stored: that is decided (record `2026-11-28-fns-008-item-7-one-emergency-line`). Its words are not. The maintainer gave a draft on 2026-11-28 and said he had not approved it. Which words does the line say?

- **A.** "For chest pain, fainting or trouble breathing, call emergency services." Claude's pick.
- **B.** "If this could be an emergency, call emergency services now."
- **C.** "In an emergency, call 911."

**Why A:** it is the maintainer's own draft, and it is the only one of the three that tells a man when to call.

**A in full.** He reads one sentence that names three signs and tells him to call emergency services. It does not tell him what any other sign means, what to do while he waits, or which number to call. It costs one fixed line of text and the screen-reader test the FNS-008 tasks already list. Later, three named signs are a short list; adding a fourth would reopen the line he wanted kept short. Safety: the line is the only safety text on the screen, so its words matter more than its look. No privacy, scoring or licence consequence: nothing is stored.

**Pros of A:** Tells a man when to call, naming three signs · The maintainer's own draft.

**Cons of A:** Other signs are not named · Adding a fourth would lengthen the line.

**B in full.** He reads one sentence that tells him to call emergency services if he thinks it may be an emergency. It names no sign, so recognising an emergency is left to him. Same cost as A. Later, nothing to keep in step. Safety: the line does not help a man decide whether what he feels is an emergency. No privacy, scoring or licence consequence.

**Pros of B:** Short; nothing to keep in step.

**Cons of B:** Does not help him decide whether it is an emergency.

**C in full.** He reads that in an emergency he calls 911. It names the number, adapted from the prototype's health disclaimer ("Call 911 in an emergency"), and names no sign. Same cost as A for a pilot where 911 is the emergency number; where a man may be somewhere it is not, the line has to change by country, which costs more. Later, 911 is the number in the United States and Canada and may not reach emergency services elsewhere. Safety: a number he can dial at once, and nothing about when. No privacy, scoring or licence consequence.

**Pros of C:** Names the number.

**Cons of C:** 911 may not work outside the US and Canada · Names no sign.

## Answer

Not answered yet.

## Consequences

What waits on it: the emergency line on the Stop screen of FNS-008 (check-in and pain, proposed in pull request #109), which is BLOCKED there until its words are approved, and so the Stop screen's build. Answering this approves only the words of the line. It does not approve FNS-008, change that there is one line, or add a symptom list, a question or advice: those were cut on purpose (record `2026-11-28-fns-008-item-7-one-emergency-line`).

Pull request #109 carried an earlier open record for the same words, `2026-11-28-fns-008-emergency-line-words`, written before records had choices and never on `main`. Its one draft sentence is choice A here. It was dropped from #109 when #109 was brought up to date on 2026-12-06, and FNS-008 names this record instead.

## Source

The draft sentence is the maintainer's, quoted in record `2026-11-28-fns-008-item-7-one-emergency-line` and in FNS-008's requirements in pull request #109. Choice B names no sign, in the spirit of his cut of 2026-11-24 of symptom lists, quoted in FNS-008's requirements. Choice C is adapted from the prototype's health disclaimer (`LEGAL_DOCS` in v254, `versions/app-v254.html` on branch `app/v241-bold`); the prototype has no Stop screen of its own. Written as an open record by the overnight run of 2026-12-05 (the maintainer's decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `emergency-words`.
