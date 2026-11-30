---
kind: decision
decision_id: 2026-11-28-pr-100-replaced-from-main
title: Pull request 100 is replaced by a new pull request from main
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: process, FNS-007, FNS-008, FNS-009
supersedes: none
---

## Question

[pull request #100](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/100) proposes the contracts for plan setup, the check-in and pain flow, and the set timer, from a branch cut from an older `main`. Is it brought up to date, or replaced?

## Answer

"Pull request #100 is replaced by a new pull request from main."

## Consequences

A new branch from `main` carries #100's three contracts over, with the maintainer's later answers applied, and #100 is closed once that pull request's `ci-gate` is green. The contract that replaces #100 (branch `claude/health-contracts-flutter`) applies it.

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
