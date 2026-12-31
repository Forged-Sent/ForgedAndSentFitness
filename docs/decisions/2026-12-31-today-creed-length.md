---
kind: decision
decision_id: 2026-12-31-today-creed-length
title: How much room should he have for his private creed?
status: open
decided_on:
decided_by: maintainer
recorded_from: The review of pull request 393 asked how much of the sentence the editor accepts.
affects: FNS-002
supersedes: none
---

## Question

[Today’s creed](2026-12-06-today-my-creed.md) is one private sentence on his phone. The prototype and the editor in pull request 393 allow 80 characters, and the review asked whether he should have more room.

- **A.** Keep the prototype’s 80-character limit. Claude's pick.
- **B.** Give him up to 280 characters for the sentence.

**Why A:** It gives him a short line to say out loud and keeps the editor consistent with the prototype.

**A in full.** He can save the same short sentence as in the prototype. Keeping the existing length check requires no new storage or layout work. A longer thought will have to be shortened. A later increase would need new layout tests. His sentence stays private on this phone. Safety, scoring and licensing are unchanged.

**Pros of A:** Easy to read at a glance · Matches the existing editor

**Cons of A:** He may need to cut a sentence short · Some symbols use more than one space in the limit

**B in full.** A longer sentence can wrap across several lines. This needs an updated length check and tests with large text and the keyboard open. The same storage can hold it. Lowering the limit later would need a way to edit longer saved sentences without losing words. More private text could be visible while the page is open. There is no change to sharing, safety, scoring or licensing.

**Pros of B:** More room for his own words · Existing sentences still fit

**Cons of B:** More scrolling with large text · Harder to lower the limit later

## Answer

Not answered yet.

## Consequences

Only a change to the provisional limit on My Mission waits on this answer. The current editor counts UTF-16 code units, as the prototype did. Keep all previously saved words intact. Whether he may [remove the sentence](2026-12-31-today-creed-remove-the-sentence.md) is a separate question. Neither answer changes who can read the sentence.

## Source

The [review of pull request 393](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/393) raised both the length limit and removal. The Claude implementation retained the prototype limit. The approved record covers writing, reading and checking a private sentence.
