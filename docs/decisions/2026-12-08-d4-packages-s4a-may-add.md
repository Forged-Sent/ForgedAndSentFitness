---
kind: decision
decision_id: 2026-12-08-d4-packages-s4a-may-add
title: A package S4a needs is approved when it is Google's, Flutter's or Firebase's own, at the pinned version, under a BSD, MIT or Apache 2.0 licence, with no open security advisory
status: decided
decided_on: 2026-12-08
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-08
affects: FNS-005, process
supersedes: none
updated: P19
---

## Question

A new package is the maintainer's decision (`AGENTS.md`, working agreement 3). Prompt [P19](../reviews/2026-11-10-prototype-to-flutter/prompts/P19-build-s4a.md) has a slice write an open record for each package it needs that is not yet in a lockfile, and build nothing that needs it until the record is decided. S4a needs several: the Firebase plugins for sign-in and Firestore in the app, and the Functions runtime, the Admin SDK, TypeScript and a test runner under `functions/`. Which of them may be added without a record each?

## Answer

> D4. A package S4a needs that is not yet in a lockfile is approved if all of this holds: it is published on pub.dev by a verified publisher of Google or Flutter (firebase.google.com, google.dev, flutter.dev, dart.dev), or on npm by the Firebase project; it is the version the project's Flutter and Firebase pins allow; its licence is BSD, MIT or Apache 2.0; and it has no open security advisory. One decided record lists each one added, with its name, version, licence and platforms. Any other package is an open record, as P19 says, and is not added.

## Consequences

A slice of S4a may add a package that meets every condition above without waiting. The pull request that adds the first one also adds one decided record that lists each package added under this decision, with its name, version, licence and platforms, and each later slice that adds one adds it to that record in its own pull request. A package that fails any condition is not added: it is an open record with choices, as P19's step 6 says, and the slice builds what does not need it.

P19's step 6 now names this decision. This decides nothing about a package for any work other than S4a.

## Source

The maintainer's written instructions for the overnight run of 2026-12-08, under "My decisions of 2026-12-08", where this is D4. Recorded by the pull request that fixes FNS-005's known problems, branch `claude/s4a-known-problems`. His merge of that pull request is the approval.
