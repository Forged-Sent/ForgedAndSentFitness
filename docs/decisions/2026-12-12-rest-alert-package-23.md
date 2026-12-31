---
kind: decision
decision_id: 2026-12-12-rest-alert-package-23
title: The rest alert moves to flutter_local_notifications 23.0.4, and the app compiles against Android SDK 37
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the project chat, 2026-12-12 (a decision card), and the maintainer's instructions for the night of 2026-12-11
affects: FNS-004, ADR-0011
supersedes: 2026-11-29-rest-alert-package
---

## Question

Pull request 119 (Dependabot) moves `flutter_local_notifications` from 22.3.3, the version the record `2026-11-29-rest-alert-package` pinned, to 23.0.4. Version 23 compiles against Android SDK 37, and the app compiled against 36, Flutter's default. Should the rest alert move to 23.0.4, with the app compiled against SDK 37?

## Answer

His instructions for the night of 2026-12-11 asked for pull request 119 to be made to pass, changing only what the new version needs. When the build needed Android SDK Platform 37, he answered the card "Install Android SDK Platform 37 on the PC to finish the notifications update (#119)?" with "Yes, install and finish #119" (2026-12-12).

## Consequences

The upgrade in [pull request 119](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/119) pins `flutter_local_notifications` at 23.0.4 in `mobile/pubspec.yaml`; `timezone` stays 0.11.2. `mobile/android/app/build.gradle.kts` sets `compileSdk = 37`, which the plugin and `androidx.core:core-ktx` 1.19.0 require (the build refuses 36). Only the build changes: `minSdk` and `targetSdk` stay Flutter's (24 and 36), no permission is added, and nothing he sees changes. The Dart code of the adapter is unchanged. This records the approved upgrade. The installed version is determined by `mobile/pubspec.yaml` and `mobile/pubspec.lock`. Recording the decision does not change those files or approve ADR-0011.

## Source

The maintainer's answer on a decision card in the project chat on 2026-12-12, and his instructions for the night of 2026-12-11 (part 4: "flutter_local_notifications 23 (#119)"). Recorded in pull request 119 by the session that made it pass.
