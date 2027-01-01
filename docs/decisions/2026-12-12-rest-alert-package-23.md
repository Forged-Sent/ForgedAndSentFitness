---
kind: decision
decision_id: 2026-12-12-rest-alert-package-23
title: The rest alert moves to flutter_local_notifications 23.0.4, and the app compiles against Android SDK 37
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the decision record in pull request 119 quoting the 2026-12-12 card and describing the 2026-12-11 instructions
affects: FNS-004, ADR-0011
supersedes: 2026-11-29-rest-alert-package
---

## Question

> Install Android SDK Platform 37 on the PC to finish the notifications update (#119)?

## Answer

His instructions for the night of 2026-12-11 asked for pull request 119 to be made to pass, changing only what the new version needs. When the build needed Android SDK Platform 37, he answered the card "Install Android SDK Platform 37 on the PC to finish the notifications update (#119)?" with "Yes, install and finish #119" (2026-12-12).

## Consequences

The card authorized installing the SDK and finishing [pull request 119](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/119). The package version comes from that pull request. The earlier instruction limited the work to what the upgrade requires.

This decision supersedes the earlier choice of 22.3.3. The app keeps 22.3.3 until the implementation in pull request 119 lands. That change pins `flutter_local_notifications` at 23.0.4 and raises `compileSdk` from 36 to 37 for the plugin and `androidx.core:core-ktx` 1.19.0. It keeps `timezone` at 0.11.2, `minSdk` at 24 and `targetSdk` at 36. It leaves permissions and the Dart adapter unchanged.

Preserving the decision changes no dependency or build setting and leaves ADR-0011 proposed.

## Source

The [original record on pull request 119](https://github.com/Forged-Sent/ForgedAndSentFitness/blob/b7ac44b74963d2ba480bf607d6c0ddc20721dc11/docs/decisions/2026-12-12-rest-alert-package-23.md) quotes the card and answer and describes the earlier instructions. The original chat was unavailable for independent verification when this record was preserved.
