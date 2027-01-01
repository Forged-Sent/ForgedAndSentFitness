---
kind: decision
decision_id: 2026-12-06-settings-appearance
title: Does he choose light or dark himself, and where is the choice kept?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed contract FNS-015 (Settings)
affects: FNS-015, FNS-005
supersedes: none
atlas_item: c-settings-appearance
code: Settings-Q1
option: B
proposed_by: sfcsmithc-afk
answer_number: 230
updated: FNS-015, FNS-005, FNS-002, P05, docs/knowledge/WORK.md
---

## Question

The app follows the phone's light or dark setting today (`ThemeMode.system` in `mobile/lib/src/app/forged_sent_app.dart`), and its golden images are drawn in both. Prototype v254's Settings has "Appearance": Dark, Light or Auto, with "Your choice is saved to your account". Whether settings travel with his account is not decided anywhere: S4a's open question W3 is about his workout plan only. Does he choose light or dark himself, and where is the choice kept?

- **A.** No choice: the app follows the phone, as it does today.
- **B.** A choice of Dark, Light or follow the phone, kept on this phone. Claude's pick.
- **C.** The same choice, kept with his account so that a new phone has it.

**Why B:** it puts light or dark in his hands at little cost, and it asks nothing about what travels with his account.

**A in full.** He sets light or dark for his whole phone, and the app follows. It costs nothing. Later, nothing to keep in step. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · Nothing to keep in step.

**Cons of A:** He cannot pick light or dark for the app alone.

**B in full.** In Settings he picks Dark, Light or follow the phone; the app changes at once and remembers it on this phone. It costs a setting kept on the phone, the switch of theme, and a test for each of the three. Later, a second phone starts at follow the phone. No privacy, safety, scoring or licence consequence.

**Pros of B:** Puts light or dark in his hands at little cost · Asks nothing about what travels with his account.

**Cons of B:** A second phone starts at follow the phone.

**C in full.** As B, and the choice is kept with his account, so a new phone signed in to it starts with it. It costs B plus a field on his account that S4a sends and reads, which its contract (FNS-005) does not list, so it is amended for it. Later, every setting that travels raises the same question, which is asked nowhere yet. No privacy, safety, scoring or licence consequence: a theme says nothing about him.

**Pros of C:** A new phone starts with his choice.

**Cons of C:** Needs FNS-005 amended for a new account field · Opens the question of which settings travel.

## Answer

**B.** A choice of Dark, Light or follow the phone, kept on this phone.

Proposed by sfcsmithc-afk in [answer 230](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/230). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Appearance item of Settings in the Atlas and the appearance section of the proposed contract FNS-015 (`docs/features/settings/requirements.md`).

This record does not approve FNS-015. If it chooses C, FNS-005 is amended to send the choice with his account, in the pull request that builds it.

## Source

The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the Settings section "Appearance" (`h-s-app`), described here and not decided; `mobile/lib/src/app/forged_sent_app.dart` for what the app does today. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-settings`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 230](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/230), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
