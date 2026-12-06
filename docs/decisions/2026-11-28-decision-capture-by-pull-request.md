---
kind: decision
decision_id: 2026-11-28-decision-capture-by-pull-request
title: Decisions given in conversation are recorded by an agent in a pull request; his merge approves
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: process
supersedes: none
---

## Question

How is an answer the maintainer gives in conversation recorded, now that answers come in conversation rather than on the Decisions page?

## Answer

"Decision capture: from now on, when I answer in conversation, an agent opens a small pull request recording it, and my merge is the approval. This replaces "only the maintainer edits the Decisions page"."

## Consequences

The rule and the record format are in this folder's [README](README.md). `AGENTS.md` says the same. The answers Q1 to A3 stay on the [Decisions page](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md); every later decision is a record here. An agent never marks anything decided outside a pull request the maintainer merged.

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
