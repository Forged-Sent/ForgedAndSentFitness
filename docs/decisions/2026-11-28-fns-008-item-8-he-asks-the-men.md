---
kind: decision
decision_id: 2026-11-28-fns-008-item-8-he-asks-the-men
title: The maintainer asks the men about adverse events; nothing is built for it
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-008
supersedes: none
---

## Question

Item 8 of FNS-008 (proposed in [pull request #100](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/100)): the pilot's adverse-event gate. Pain reports that never leave the phone cannot be reviewed. How does the maintainer learn of them?

## Answer

"Item 8: I will ask the men directly. Nothing is built and nothing leaves the phone."

## Consequences

No export, report or message is built for pain reports. They stay on the phone. The contract that replaces #100 (branch `claude/health-contracts-flutter`) applies it.

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
